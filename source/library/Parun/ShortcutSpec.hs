{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Shortcut and its call in
-- Parun.Engine.Engine.priorityDecision -- CR 733.2's shortcuts, on real loops.
-- The scenarios under data/scenarios/shortcut drive whole games; what is here
-- reads what a scenario can't: the game state whole against the one playing by
-- hand reaches, the prompts as asked, a host's limits and a third player.
module Parun.ShortcutSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Limit as Limit
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Shortcut as Shortcut
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Int as Int
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayedDecision as PlayedDecision
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Response as Response
import qualified Parun.Types.ShortcutAnswer as ShortcutAnswer
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPick as ShortcutPick
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.StackTop as StackTop
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- A loop on a board: which action begins or goes on with a pass once the stack
-- is empty, whether it begins one, the answers its prompts want, and which of
-- the passes offered is the whole one.
data Combo = MkCombo
  { board :: GameState.GameState,
    going :: GameState.GameState -> [Action.Action] -> Maybe (Action.Action, Bool),
    answering :: forall r. GameState.GameState -> Prompt.Prompt r -> Maybe r,
    whole :: Natural.Natural
  }

-- What Alice is to do: this many passes by hand, then propose each of these
-- counts in turn, a zero stopping at the question, then stop at her next
-- decision.
data Plan = MkPlan
  { begun :: Natural.Natural,
    byHand :: Natural.Natural,
    proposing :: [Natural.Natural],
    -- The most each proposal prompt allowed.
    allowed :: [Natural.Natural],
    -- Each review asked, what it was shown, and where it could stop.
    reviews :: [(PlayerId.PlayerId, ShortcutProposal.ShortcutProposal, [ShortcutPoint.ShortcutPoint])]
  }

planned :: Natural.Natural -> [Natural.Natural] -> Plan
planned hand counts = MkPlan {begun = 0, byHand = hand, proposing = counts, allowed = [], reviews = []}

-- Where each player stops the shortcut, those missing accepting it.
type Stops = Map.Map PlayerId.PlayerId ShortcutPoint.ShortcutPoint

-- A question left standing.
data Standing where
  MkStanding :: Plan -> Asked.Asked GameState.GameState r -> Standing

-- Play a combo's priority window until a player other than Alice who stopped
-- a shortcut is to act, or Alice has carried out her plan.
playing :: Combo -> Stops -> Plan -> Maybe Standing
playing = playingOn Engine.priorityRounds

-- The same, played by this rather than one window's decisions.
playingOn :: Game.Type.Game a -> Combo -> Stops -> Plan -> Maybe Standing
playingOn from combo stops plan0 =
  let go :: Plan -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe Standing
      go plan program = case program of
        Program.Return _ -> Nothing
        Program.Then asked _ k ->
          let settled = Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked)))
           in case Asked.prompt asked of
                Prompt.ChooseAction _ pid menu
                  | pid /= S.alice -> if Foldable.elem Action.Pass menu then go plan (k Action.Pass) else Just (MkStanding plan asked)
                  | not settled -> go plan (k Action.Pass)
                  | Just (action, begins) <- going combo (Asked.game asked) menu,
                    not begins || begun plan < byHand plan ->
                      go (if begins then plan {begun = begun plan + 1} else plan) (k action)
                  | Foldable.elem Action.RepeatPass menu, _ : _ <- proposing plan -> go plan (k Action.RepeatPass)
                  | otherwise -> Just (MkStanding plan asked)
                Prompt.ProposeShortcut _ _ passes
                  | times : rest <- proposing plan,
                    times > 0 ->
                      go
                        plan {proposing = rest, allowed = allowed plan <> fmap (ShortcutPass.most . snd) (filter ((== whole combo) . fst) (zip [0 ..] (NonEmpty.toList passes)))}
                        (k (Just (ShortcutRepeat.MkShortcutRepeat (whole combo) times)))
                  | otherwise -> Just (MkStanding plan asked)
                Prompt.ReviewShortcut _ pid proposal points -> go plan {reviews = reviews plan <> [(pid, proposal, points)]} (k (Map.lookup pid stops))
                prompt -> go plan (k (Maybe.fromMaybe (S.identityAnswer prompt) (answering combo (Asked.game asked) prompt)))
   in go plan0 (programOf (board combo) from)

-- The same through whole turns, Alice beginning one pass in each step of hers of
-- these names, with nothing on the stack, until she has carried out her plan or
-- is not offered what it has her propose.
visiting :: [Phase.Phase] -> Combo -> Stops -> Plan -> Maybe Standing
visiting phases combo stops plan0 =
  let go :: Int -> Plan -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe Standing
      go visited plan program = case program of
        Program.Return _ -> Nothing
        Program.Then asked _ k ->
          let gs = Asked.game asked
              visit = Foldable.length (filter (isStep . LoggedEvent.event) (Foldable.toList (Game.gameLog gs)))
           in case Asked.prompt asked of
                Prompt.ChooseAction _ pid menu
                  | pid /= S.alice || TurnRegisters.activePlayer (GameState.turn gs) /= S.alice || not (Foldable.null (stackOf gs)) || Foldable.notElem (TurnRegisters.phase (GameState.turn gs)) phases -> go visited plan (k Action.Pass)
                  | Just (action, False) <- going combo gs menu -> go visited plan (k action)
                  | visit == visited -> go visited plan (k Action.Pass)
                  | begun plan < byHand plan -> case going combo gs menu of
                      Just (action, _) -> go visit plan {begun = begun plan + 1} (k action)
                      Nothing -> go visited plan (k Action.Pass)
                  | Foldable.elem Action.RepeatPass menu, _ : _ <- proposing plan -> go visited plan (k Action.RepeatPass)
                  | otherwise -> Just (MkStanding plan asked)
                Prompt.ProposeShortcut _ _ passes
                  | times : rest <- proposing plan, times > 0 -> go visited plan {proposing = rest, allowed = allowed plan <> [ShortcutPass.most (NonEmpty.head passes)]} (k (Just (ShortcutRepeat.MkShortcutRepeat 0 times)))
                  | otherwise -> Just (MkStanding plan asked)
                Prompt.ReviewShortcut _ pid proposal points -> go visited plan {reviews = reviews plan <> [(pid, proposal, points)]} (k (Map.lookup pid stops))
                prompt -> go visited plan (k (Maybe.fromMaybe (S.identityAnswer prompt) (answering combo gs prompt)))
      isStep event = case event of
        GameEvent.StepBegan began -> StepBegan.player began == S.alice
        _ -> False
   in go (-1) plan0 (programOf (board combo) Engine.playGame)

programOf :: GameState.GameState -> Game.Type.Game a -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState)
programOf gs game = State.runStateT game gs

gameOf :: Standing -> GameState.GameState
gameOf (MkStanding _ asked) = Asked.game asked

planOf :: Standing -> Plan
planOf (MkStanding plan _) = plan

menuOf :: Standing -> Maybe (PlayerId.PlayerId, [Action.Action])
menuOf (MkStanding _ asked) = case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> Just (pid, menu)
  _ -> Nothing

-- The game with Alice to act in a priority window of her main phase, on a
-- board of settled permanents of hers.
staged :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> NonEmpty.NonEmpty PlayerId.PlayerId -> [String] -> m ([ObjectId.ObjectId], GameState.GameState)
staged s registry players names = do
  printings <- traverse (S.printingOf s registry) names
  let add gs printing = let (oid, next) = S.addPermanent printing S.alice gs in (next, oid)
      (built, oids) = Traversable.mapAccumL add (Setup.emptyGame players) printings
      ready gs = gs {GameState.objects = fmap (\o -> o {Object.sickness = Sickness.Settled S.alice}) (GameState.objects gs), GameState.turn = (GameState.turn gs) {TurnRegisters.phase = S.precombatMain, TurnRegisters.priority = Just S.alice}}
  pure (oids, ready built)

activation :: [Action.Action] -> Maybe (Action.Action, Bool)
activation menu = Maybe.listToMaybe $ do
  action@Action.Activate {} <- menu
  pure (action, True)

-- Presence of Gond on Grizzly Bears beside Intruder Alarm: each token untaps
-- the Bears.
gond :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> NonEmpty.NonEmpty PlayerId.PlayerId -> m Combo
gond s registry players = do
  (oids, gs) <- staged s registry players ["Grizzly Bears", "Presence of Gond", "Intruder Alarm"]
  let enchanted = case oids of
        bears : aura : _ -> S.attachTo aura (Recipient.ToCreature bears) gs
        _ -> gs
  pure MkCombo {board = enchanted, going = const activation, answering = \_ _ -> Nothing, whole = 0}

-- The same, each token then sacrificed to Ashnod's Altar: the pass's second
-- action names an object its first made.
altar :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> NonEmpty.NonEmpty PlayerId.PlayerId -> m Combo
altar s registry players = do
  loop <- gond s registry players
  printing <- S.printingOf s registry "Ashnod's Altar"
  let gs = snd (S.addPermanent printing S.alice (board loop))
      tokens now = filter (\oid -> fmap Object.owner (Map.lookup oid (GameState.objects now)) == Just S.alice) (Set.toAscList (Set.difference (GameState.battlefield now) (GameState.battlefield gs)))
      choosing :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      choosing now prompt = case prompt of
        Prompt.ChooseSacrifices {} -> Just (Set.fromList (take 1 (tokens now)))
        _ -> Nothing
      next now menu =
        if Foldable.null (tokens now)
          then activation menu
          else Maybe.listToMaybe $ do
            action@Action.ActivateManaAbility {} <- menu
            pure (action, False)
  pure loop {board = gs, going = next, answering = choosing}

-- Ashnod's Altar, Melira and Kitchen Finks: the Finks persists each time, a
-- new object each time (CR 400.7).
finks :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m Combo
finks s registry = do
  (_, gs) <- staged s registry S.bothPlayers ["Ashnod's Altar", "Melira, Sylvok Outcast", "Kitchen Finks"]
  let choosing :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      choosing now prompt = case prompt of
        Prompt.ChooseSacrifices _ _ _ offered _ _ -> Just (Set.fromList (filter (\oid -> Set.member (CardName.MkCardName (Text.pack "Kitchen Finks")) (ProjectedCharacteristics.names (Projection.project oid now))) offered))
        _ -> Nothing
      sacrifice menu = Maybe.listToMaybe $ do
        action@Action.ActivateManaAbility {} <- menu
        pure (action, True)
  pure MkCombo {board = gs, going = const sacrifice, answering = choosing, whole = 0}

-- Kiki-Jiki and Felidar Guardian: each token flickers Kiki-Jiki, which comes
-- back untapped, a new object.
kiki :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> m Combo
kiki s registry partner = do
  (oids, gs) <- staged s registry S.bothPlayers ["Kiki-Jiki, Mirror Breaker", partner]
  let -- Kiki-Jiki where it is offered, else the partner that is no token.
      choosing :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      choosing now prompt = case prompt of
        Prompt.ChooseTargets _ _ _ offered ->
          let named recipient = Foldable.any (\oid -> Set.member (CardName.MkCardName (Text.pack "Kiki-Jiki, Mirror Breaker")) (ProjectedCharacteristics.names (Projection.project oid now))) (Recipient.objectOf recipient)
              first recipient = Foldable.elem (Recipient.objectOf recipient) (fmap Just (drop 1 oids))
              aims (_, legal) = Set.fromList (take 1 (filter named (Set.toList legal) <> filter first (Set.toList legal)))
           in Just (fmap aims offered)
        Prompt.ChooseOptional {} -> Just OptionalDecision.Exercises
        _ -> Nothing
  pure MkCombo {board = gs, going = const activation, answering = choosing, whole = 0}

-- Basalt Monolith wearing Power Artifact: three mana, one of it to untap. A
-- pass is two actions; the untapping alone doesn't repeat, since paying for it
-- beside an untapped Monolith would ask what to tap.
monolith :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m Combo
monolith s registry = do
  (oids, gs) <- staged s registry S.bothPlayers ["Basalt Monolith", "Power Artifact"]
  let enchanted = case oids of
        stone : aura : _ -> S.attachTo aura (Recipient.ToObject stone) gs
        _ -> gs
      tapping menu = Maybe.listToMaybe $ do
        action@Action.ActivateManaAbility {} <- menu
        pure (action, True)
      -- Untap only once tapped, so the mana ability is off the menu.
      next menu = case tapping menu of
        Just found -> Just found
        Nothing -> fmap (\(action, _) -> (action, False)) (activation menu)
  pure MkCombo {board = enchanted, going = const next, answering = \_ _ -> Nothing, whole = 0}

-- Warren Soultrader and Chatterfang: each sacrifice makes a Treasure and the
-- Squirrel the next one takes. With `cracking`, a pass begins by tapping the
-- last pass's Treasure for mana.
soultrader :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m Combo
soultrader s registry cracking = do
  (oids, gs) <- staged s registry S.bothPlayers ["Warren Soultrader", "Chatterfang, Squirrel General", "Grizzly Bears"]
  let choosing :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      choosing _ prompt = case prompt of
        Prompt.ChooseSacrifices _ _ _ offered _ _ -> Just (Set.fromList (filter (\oid -> Foldable.notElem oid (take 2 oids)) offered))
        _ -> Nothing
      sacrifice begins menu = Maybe.listToMaybe $ do
        action@(Action.Activate oid _) <- menu
        Monad.guard (Foldable.elem oid (take 1 oids))
        pure (action, begins)
      crack menu = Maybe.listToMaybe $ do
        action@Action.ActivateManaAbility {} <- menu
        pure (action, True)
      next menu = case crack menu of
        Just found | cracking -> Just found
        _ -> sacrifice (not cracking) menu
  pure MkCombo {board = gs, going = const next, answering = choosing, whole = 0}

-- Savage Ventmaw and Aggravated Assault: attacking pays for another combat.
-- These permanents of Bob's block what they may.
ventmaw :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> m Combo
ventmaw s registry alices bobs = do
  gs <- turns s registry (["Savage Ventmaw", "Aggravated Assault"] <> alices)
  blocking <- traverse (S.printingOf s registry) bobs
  let choosing :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      choosing _ prompt = case prompt of
        Prompt.DeclareAttackers _ _ able -> Just able
        Prompt.DeclareBands _ _ able -> Just [Set.fromList (fmap fst able)]
        Prompt.DeclareBlockers _ _ able attackers -> Just (Map.fromList (fmap (\(oid, _) -> (oid, Set.fromList (take 1 attackers))) able))
        _ -> Nothing
  pure MkCombo {board = Foldable.foldl' (\now printing -> snd (S.addPermanent printing S.bob now)) gs blocking, going = const activation, answering = choosing, whole = 0}

-- A loop's board with nobody drawing, played on through each turn.
undrawn :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Combo -> m Combo
undrawn s registry combo = do
  appeasement <- S.printingOf s registry "Dragon Appeasement"
  let gs = snd (S.addPermanent appeasement S.bob (snd (S.addPermanent appeasement S.alice (board combo))))
  pure combo {board = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.remaining = S.phasesAfter S.precombatMain}}}

-- A loop's board as a Grand Melee game (CR 807), each player with three cards
-- to draw, Alice's marker's turn at her precombat main phase and each other
-- marker's at its start.
melee :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Combo -> m Combo
melee s registry combo = do
  island <- S.printingOf s registry "Island"
  let gs = board combo
      stocked = Foldable.foldl' (\now pid -> snd (S.addLibraryCard island pid now)) gs (foldMap (replicate 3) (GameState.seating gs))
  pure combo {board = GrandMelee.setUp stocked {GameState.turn = (GameState.turn stocked) {TurnRegisters.remaining = S.phasesAfter S.precombatMain}}}

eightPlayers :: NonEmpty.NonEmpty PlayerId.PlayerId
eightPlayers = fmap PlayerId.MkPlayerId (0 NonEmpty.:| [1 .. 7])

-- Where each other marker's turn is.
elsewhere :: GameState.GameState -> [(PlayerId.PlayerId, Phase.Phase)]
elsewhere = drop 1 . Turn.runningTurns

-- How many object ids others handed out between the decisions Alice's turn
-- could repeat.
between :: GameState.GameState -> [Word.Word64]
between gs =
  let decided = Foldable.toList (LoopTrail.played (TurnRegisters.loopTrail (GameState.turn gs)))
      gap was is = ObjectId.unwrap (PlayedDecision.nextObject is) - ObjectId.unwrap (PlayedDecision.nextObject was) - PlayedDecision.made was
   in zipWith gap decided (drop 1 decided)

-- Two Wardens' triggers on the stack (`triggered`).
wardens :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Limits.Limits -> m (Maybe Passing)
wardens s registry limits = triggered s registry limits ["Soul Warden", "Essence Warden"]

-- A trigger of each of these on the stack, from a token Presence of Gond made,
-- and what is asked with Alice first to act on them. Bob has a card to mill.
triggered :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Limits.Limits -> [String] -> m (Maybe Passing)
triggered s registry limits names = do
  (oids, gs) <- staged s registry S.bothPlayers (["Grizzly Bears", "Presence of Gond"] <> names)
  island <- S.printingOf s registry "Island"
  let enchanted = case oids of
        bears : aura : _ -> S.attachTo aura (Recipient.ToCreature bears) gs
        _ -> gs
      tokensOf now = Set.difference (GameState.battlefield now) (GameState.battlefield gs)
      go :: Program.Program (Asked.Asked GameState.GameState) ((), GameState.GameState) -> Maybe Passing
      go program = case program of
        Program.Return _ -> Nothing
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.ChooseAction _ pid menu
            | pid == S.alice, Set.size (tokensOf (Asked.game asked)) > 0 -> Just (MkPassing (Asked.game asked) menu k)
            | Foldable.null (stackOf (Asked.game asked)), Just (action, _) <- activation menu -> go (k action)
            | otherwise -> go (k Action.Pass)
          prompt -> go (k (S.identityAnswer prompt))
  pure (go (programOf (Limit.under limits (snd (S.addLibraryCard island S.bob enchanted))) Engine.priorityRounds))

-- A menu, the game it is asked in, and what follows an answer.
data Passing = MkPassing GameState.GameState [Action.Action] (Action.Action -> Program.Program (Asked.Asked GameState.GameState) ((), GameState.GameState))

-- Alice's turn from her precombat main phase, then the next, with this creature
-- of hers attacking once and three cards in each library.
turns :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m GameState.GameState
turns s registry names = do
  (_, gs) <- staged s registry S.bothPlayers names
  island <- S.printingOf s registry "Island"
  let stocked = Foldable.foldl' (\now pid -> snd (S.addLibraryCard island pid now)) gs ([S.alice, S.bob] <> [S.alice, S.bob] <> [S.alice, S.bob])
  pure stocked {GameState.turn = (GameState.turn stocked) {TurnRegisters.remaining = S.phasesAfter S.precombatMain}}

-- The game at each question at priority, playing on from a board, everybody
-- passing; or from Alice's first in the first step given, everybody passing to
-- the other as one proposal, accepted.
unfolding :: Maybe (StepBegan.StepBegan, StepBegan.StepBegan) -> GameState.GameState -> [GameState.GameState]
unfolding plan0 gs0 =
  let go :: Maybe (StepBegan.StepBegan, StepBegan.StepBegan) -> Program.Program (Asked.Asked GameState.GameState) a -> [GameState.GameState]
      go plan program = case program of
        Program.Return _ -> []
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.ChooseAction _ pid menu
            | Just (from, _) <- plan, pid == S.alice, inStep (Asked.game asked) == from, Foldable.elem Action.PassAhead menu -> go plan (k Action.PassAhead)
            | otherwise -> Asked.game asked : go plan (k Action.Pass)
          Prompt.ProposeShortcut _ _ offered -> case List.findIndex (\pass -> ShortcutPass.upTo pass == fmap snd plan && not (ShortcutPass.exhausted pass)) (NonEmpty.toList offered) of
            Just which -> go Nothing (k (Just (ShortcutRepeat.MkShortcutRepeat (Int.toNaturalSaturating which) 1)))
            Nothing -> []
          Prompt.DeclareAttackers _ _ able -> go plan (k able)
          prompt -> go plan (k (S.identityAnswer prompt))
   in go plan0 (programOf gs0 Engine.playGame)

-- Everyone passing as Alice is offered it at the first question at priority.
ahead :: Game.Type.Game a -> GameState.GameState -> Maybe (GameState.GameState, NonEmpty.NonEmpty ShortcutPass.ShortcutPass)
ahead from gs0 =
  let go :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (GameState.GameState, NonEmpty.NonEmpty ShortcutPass.ShortcutPass)
      go program = case program of
        Program.Return _ -> Nothing
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.ChooseAction {} -> go (k Action.PassAhead)
          Prompt.ProposeShortcut _ _ offered -> Just (Asked.game asked, offered)
          prompt -> go (k (S.identityAnswer prompt))
   in go (programOf gs0 from)

inStep :: GameState.GameState -> StepBegan.StepBegan
inStep gs = StepBegan.MkStepBegan (TurnRegisters.phase (GameState.turn gs)) (TurnRegisters.activePlayer (GameState.turn gs))

stackOf :: GameState.GameState -> [ObjectId.ObjectId]
stackOf = TurnRegisters.stack . GameState.turn

-- From an answer, everyone passing and every shortcut proposed and accepted,
-- until this many questions at priority have been answered or Alice may act on
-- an empty stack: the proposal's one pass, if one was made, and where it ended.
passed :: Natural.Natural -> Action.Action -> Passing -> ([ShortcutPass.ShortcutPass], GameState.GameState)
passed most action (MkPassing _ _ k0) =
  let go :: Natural.Natural -> Program.Program (Asked.Asked GameState.GameState) ((), GameState.GameState) -> ([ShortcutPass.ShortcutPass], GameState.GameState)
      go n program = case program of
        Program.Return ((), gs) -> ([], gs)
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.ChooseAction {}
            | n == 0 || Foldable.null (stackOf (Asked.game asked)) -> ([], Asked.game asked)
            | otherwise -> go (n - 1) (k Action.Pass)
          Prompt.ProposeShortcut _ _ (pass NonEmpty.:| _) -> Bifunctor.first (pass :) (go n (k (Just (ShortcutRepeat.MkShortcutRepeat 0 1))))
          prompt -> go n (k (S.identityAnswer prompt))
   in go most (k0 action)

lightning :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> PlayerId.PlayerId -> Combo -> m Combo
lightning s registry pid combo = do
  bolt <- S.printingOf s registry "Lightning Bolt"
  mountain <- S.printingOf s registry "Mountain"
  pure combo {board = snd (S.addPermanent mountain pid (snd (S.addHandCard bolt pid (board combo))))}

-- With this permanent on Alice's side too, its trigger ordered with others:
-- the last offered goes on the stack first.
ordering :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> Combo -> m Combo
ordering s registry name combo = do
  printing <- S.printingOf s registry name
  let reversing :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      reversing now prompt = case prompt of
        Prompt.OrderTriggers _ _ entries -> Just (reverse (zipWith const [0 ..] entries))
        _ -> answering combo now prompt
  pure combo {board = snd (S.addPermanent printing S.alice (board combo)), answering = reversing}

-- With Auriok Champion on Bob's side, who gains the life each time.
champion :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Combo -> m Combo
champion s registry combo = do
  printing <- S.printingOf s registry "Auriok Champion"
  let gaining :: GameState.GameState -> Prompt.Prompt r -> Maybe r
      gaining now prompt = case prompt of
        Prompt.ChooseOptional {} -> Just OptionalDecision.Exercises
        _ -> answering combo now prompt
  pure combo {board = snd (S.addPermanent printing S.bob (board combo)), answering = gaining}

-- Who acts next, whether they may pass, and the game, where Bob stops here the
-- two repeats Alice proposes after a pass by hand; this player reviews last.
resumed :: Combo -> PlayerId.PlayerId -> ShortcutPoint.ShortcutPoint -> Maybe (PlayerId.PlayerId, Bool, GameState.GameState)
resumed combo latest point =
  let go :: Bool -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (PlayerId.PlayerId, Bool, GameState.GameState)
      go agreed program = case program of
        Program.Return _ -> Nothing
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.ChooseAction _ pid menu
            | agreed -> Just (pid, Foldable.elem Action.Pass menu, Asked.game asked)
            | Foldable.elem Action.RepeatPass menu -> go False (k Action.RepeatPass)
            | pid == S.alice, Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked))), Just (action, _) <- activation menu -> go False (k action)
            | otherwise -> go False (k Action.Pass)
          Prompt.ProposeShortcut {} -> go False (k (Just (ShortcutRepeat.MkShortcutRepeat 0 2)))
          Prompt.ReviewShortcut _ pid _ _ -> go (pid == latest) (k (if pid == S.bob then Just point else Nothing))
          prompt -> go agreed (k (Maybe.fromMaybe (S.identityAnswer prompt) (answering combo (Asked.game asked) prompt)))
   in go False (programOf (board combo) Engine.priorityRounds)

-- A window this player has just shortened a shortcut to (CR 733.2c).
stoppedBy :: PlayerId.PlayerId -> LoopTrail.LoopTrail
stoppedBy pid = LoopTrail.empty {LoopTrail.stopping = Just (pid, Action.Pass)}

at :: Natural.Natural -> Natural.Natural -> ShortcutPoint.ShortcutPoint
at = ShortcutPoint.MkShortcutPoint

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Shortcut" $ do
  let reaches name combo hand times = Spec.it s ("CR 733.2a " <> name <> ": a shortcut leaves the game exactly as playing every pass by hand does") $ do
        loop <- combo
        let shortened = playing loop Map.empty (planned hand [times])
            played = playing loop Map.empty (planned (hand + times) [])
        Spec.assertEqWith s "one proposal, which every pass by hand has none of" (fmap (Foldable.length . allowed . planOf) shortened, fmap (begun . planOf) played) (Just 1, Just (hand + times))
        Spec.assertBool s (fmap gameOf shortened == fmap gameOf played) "the same game state"
        Spec.assertBool s (fmap gameOf shortened /= fmap gameOf (playing loop Map.empty (planned hand []))) "and not the one it was proposed in"
  reaches "Presence of Gond and Intruder Alarm" (gond s registry S.bothPlayers) 1 4
  reaches "Presence of Gond, Intruder Alarm and Ashnod's Altar" (altar s registry S.bothPlayers) 1 4
  reaches "Ashnod's Altar, Melira and Kitchen Finks" (finks s registry) 1 4
  reaches "Kiki-Jiki and Felidar Guardian" (kiki s registry "Felidar Guardian") 2 3
  reaches "Presence of Gond and Intruder Alarm, an opponent's Auriok Champion triggering" (gond s registry S.bothPlayers >>= champion s registry) 1 4
  reaches "Basalt Monolith and Power Artifact" (monolith s registry) 1 4
  reaches "Warren Soultrader and Chatterfang" (soultrader s registry False) 2 4
  reaches "Warren Soultrader, Chatterfang and each Treasure" (soultrader s registry True) 2 4

  let crossing name phases combo hand times = Spec.it s ("CR 733.2a " <> name <> ": a pass that leaves its step is repeated, leaving the game exactly as playing every pass by hand does") $ do
        loop <- combo
        let shortened = visiting phases loop Map.empty (planned hand [times])
            played = visiting phases loop Map.empty (planned (hand + times) [])
        Spec.assertBool s (fmap gameOf shortened == fmap gameOf played) "the same game state"
        Spec.assertEqWith s "one proposal, which every pass by hand has none of" (fmap (Foldable.length . allowed . planOf) shortened, fmap (begun . planOf) played) (Just 1, Just (hand + times))
        Spec.assertBool s (fmap gameOf shortened /= fmap gameOf (visiting phases loop Map.empty (planned hand []))) "and not the one it was proposed in"
  crossing "Savage Ventmaw and Aggravated Assault, combat after combat" [Phase.PostcombatMain] (ventmaw s registry [] []) 1 2
  crossing "Savage Ventmaw and Aggravated Assault, blocked by Fog Bank each time" [Phase.PostcombatMain] (ventmaw s registry [] ["Fog Bank"]) 1 3
  -- CR 400.7: the Finks each turn is what the last turn's became.
  crossing "Ashnod's Altar, Melira and Kitchen Finks, once a turn with nobody drawing" [Phase.PrecombatMain] (finks s registry >>= undrawn s registry) 1 2

  Spec.it s "CR 733.2a a pass that leaves its step is repeated only from a step of the same name, through the same steps" $ do
    loop <- monolith s registry
    let combat = Phase.Combat CombatStep.BeginningOfCombat
        ending = Phase.Combat CombatStep.EndOfCombat
        -- One pass begun in this phase, with these steps to come: whether it can
        -- be repeated from the next main phase.
        offered from steps =
          let gs = board loop
              staging = loop {board = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.phase = from, TurnRegisters.remaining = Seq.fromList steps <> S.phasesAfter Phase.PostcombatMain}}}
           in case visiting [from, main'] staging Map.empty (planned 1 [0]) of
                Just (MkStanding _ asked) -> Just (TurnRegisters.phase (GameState.turn (Asked.game asked)), case Asked.prompt asked of Prompt.ProposeShortcut {} -> True; _ -> False)
                Nothing -> Nothing
        main' = Phase.PostcombatMain
    Spec.assertEqWith s "the same steps ahead" (offered main' [combat, main', combat, main']) (Just (main', True))
    Spec.assertEqWith s "from the other main phase" (offered Phase.PrecombatMain [combat, main', combat, main']) (Just (main', False))
    Spec.assertEqWith s "other steps ahead" (offered main' [combat, main', ending, main']) (Just (main', False))

  Spec.it s "CR 733.2b a player may stop a shortcut before declaring blockers in a later combat" $ do
    loop <- ventmaw s registry [] ["Fog Bank"]
    let stoppable = visiting [Phase.PostcombatMain] loop Map.empty (planned 1 [2])
        steps = fmap (foldMap (\(_, proposal, points) -> fmap (\point -> List.genericDrop (ShortcutPoint.step point) (NonEmpty.toList (ShortcutProposal.steps proposal))) points) . reviews . planOf) stoppable
    Spec.assertEqWith s "once a combat, where he passes as attackers are declared" (fmap (fmap (fmap (\step -> (ShortcutStep.player step, StepBegan.phase (ShortcutStep.during step), fmap ShortcutAnswer.kind (ShortcutStep.choices step))) . take 1)) steps) (Just (replicate 2 [(S.bob, Phase.Combat CombatStep.DeclareAttackers, [PromptKind.DeclareBlockers])]))

  Spec.it s "CR 733.2b a shortened shortcut leaves the game exactly as playing by hand to that point does" $ do
    loop <- gond s registry S.bothPlayers >>= lightning s registry S.bob
    let stopped = playing loop (Map.singleton S.bob (at 2 2)) (planned 1 [4])
        -- Bob's fifth decision: two in each pass, the ability then the trigger.
        nth :: Int -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe GameState.GameState
        nth n program = case program of
          Program.Return _ -> Nothing
          Program.Then asked _ k -> case Asked.prompt asked of
            Prompt.ChooseAction _ pid menu
              | pid == S.bob -> if n == 1 then Just (Asked.game asked) else nth (n - 1) (k Action.Pass)
              | Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked))), Just (action, _) <- activation menu -> nth n (k action)
              | otherwise -> nth n (k Action.Pass)
            prompt -> nth n (k (S.identityAnswer prompt))
    Spec.assertEqWith s "Bob is to act, and may not pass, nor propose to" (fmap (Bifunctor.second (Foldable.any (\action -> action == Action.Pass || action == Action.PassAhead))) (stopped >>= menuOf)) (Just (S.bob, False))
    Spec.assertBool s (fmap gameOf stopped == nth 5 (programOf (board loop) Engine.priorityRounds)) "the same game state"

  Spec.it s "a proposal is capped at the host's repeat limit, and none is offered at zero" $ do
    loop <- gond s registry S.bothPlayers
    let limited n = loop {board = Limit.under Limits.standard {Limits.repeats = n} (board loop)}
        capped = playing (limited 2) Map.empty (planned 1 [3, 2])
    -- Three is more than the prompt offers, so it takes the proposal back and
    -- Alice is asked for an action again.
    Spec.assertEqWith s "the most offered, each time" (fmap (allowed . planOf) capped) (Just [2, 2])
    Spec.assertBool s (fmap gameOf capped == fmap gameOf (playing loop {board = board (limited 2)} Map.empty (planned 3 []))) "the second proposal is taken"
    Spec.assertEqWith s "no limit, no offer" (fmap (allowed . planOf) (playing (limited 0) Map.empty (planned 1 [1]))) (Just [])

  Spec.it s "a count the object limit cuts short is asked again with the count the loop can do" $ do
    loop <- gond s registry S.bothPlayers
    let objects = Map.size (GameState.objects (board loop))
        limited = loop {board = Limit.under Limits.standard {Limits.objects = 4 + Int.toNaturalSaturating objects} (board loop)}
        cut = playing limited Map.empty (planned 1 [9, 3])
    Spec.assertEqWith s "the most offered, then once cut" (fmap (allowed . planOf) cut) (Just [100, 3])
    Spec.assertBool s (fmap gameOf cut == fmap gameOf (playing limited Map.empty (planned 4 []))) "three more passes, as asked the second time"

  Spec.it s "a step tells what is on top of the stack, and a pass that it ran out" $ do
    loop <- gond s registry S.bothPlayers
    let placed n = Maybe.listToMaybe (drop n (Map.keys (GameState.objects (board loop))))
        short = loop {board = Limit.under Limits.standard {Limits.objects = 4 + Int.toNaturalSaturating (Map.size (GameState.objects (board loop)))} (board loop)}
        offered combo counts = case playing combo Map.empty (planned 1 counts) of
          Just (MkStanding _ asked) | Prompt.ProposeShortcut _ _ (pass NonEmpty.:| _) <- Asked.prompt asked -> Just pass
          _ -> Nothing
        ability = Just . StackTop.Ability . placed
    Spec.assertEqWith s "the Bears' ability, then the Alarm's" (fmap (fmap ShortcutStep.top . NonEmpty.toList . ShortcutPass.steps) (offered loop [0])) (Just [Nothing, ability 0, ability 0, ability 2, ability 2])
    Spec.assertEqWith s "untried, then cut short" (fmap ShortcutPass.exhausted (offered loop [0]), fmap ShortcutPass.exhausted (offered short [9, 0])) (Just False, Just True)

  Spec.it s "CR 733.2a a step tells what each player chose after it, naming what a repeat would" $ do
    loop <- gond s registry S.bothPlayers >>= champion s registry
    trader <- soultrader s registry False
    persisting <- finks s registry >>= ordering s registry "Zulaport Cutthroat"
    let offered combo = case playing combo Map.empty (planned 2 [0]) of
          Just (MkStanding _ asked) | Prompt.ProposeShortcut _ _ (pass NonEmpty.:| _) <- Asked.prompt asked -> Just (Asked.game asked, fmap ShortcutStep.choices (NonEmpty.toList (ShortcutPass.steps pass)))
          _ -> Nothing
        gains = ShortcutAnswer.MkShortcutAnswer S.bob PromptKind.ChooseOptional (Response.ChoseOptional OptionalDecision.Exercises) Nothing
        sacrificed = do
          (gs, choices) <- offered trader
          pure $ do
            ShortcutAnswer.MkShortcutAnswer _ _ (Response.ChoseSacrifices oids) _ <- Foldable.fold choices
            pure (fmap (\oid -> Game.zoneOf oid gs) (Set.toList oids))
        triggering = do
          (gs, choices) <- offered persisting
          pure $ do
            Just (ShortcutPick.Triggers entries) <- fmap ShortcutAnswer.pick (Foldable.fold choices)
            pure (fmap (\entry -> case TriggerEntry.source entry of TriggerSource.OfObject oid -> Game.zoneOf oid gs; TriggerSource.Sourceless -> Nothing) entries)
    Spec.assertEqWith s "CR 400.7 the sources of triggers ordered, as they are now" triggering (Just [[Just Zone.Battlefield, Just Zone.Battlefield]])
    Spec.assertEqWith s "Bob's life, where the Champion's trigger resolves" (fmap (filter (Foldable.elem gains) . snd) (offered loop)) (Just [[gains]])
    Spec.assertEqWith s "the Squirrel a repeat sacrifices, not the last one" sacrificed (Just [[Just Zone.Battlefield]])

  Spec.it s "a step naming what the last pass made shows what the first repeat uses" $ do
    loop <- soultrader s registry True
    let offered = case playing loop Map.empty (planned 2 [0]) of
          Just (MkStanding _ asked) | Prompt.ProposeShortcut _ _ (pass NonEmpty.:| _) <- Asked.prompt asked -> Just (NonEmpty.head (ShortcutPass.steps pass))
          _ -> Nothing
        next = playing loop Map.empty (planned 2 []) >>= menuOf >>= \(_, menu) -> fmap fst (going loop (board loop) menu)
    Spec.assertEqWith s "the Treasure on the battlefield" (fmap ShortcutStep.action offered) next

  Spec.it s "CR 733.2a everyone passing leaves the game exactly as passing by hand does" $ do
    found <- wardens s registry Limits.standard
    let shortened = fmap (passed 0 Action.PassAhead) found
        steps = foldMap (foldMap (fmap (\step -> (ShortcutStep.player step, ShortcutStep.action step)) . NonEmpty.toList . ShortcutPass.steps) . fst) shortened
    Spec.assertBool s (fmap snd shortened == fmap (snd . passed 3 Action.Pass) found) "the same game state"
    Spec.assertEqWith s "with the stack empty" (fmap (stackOf . snd) shortened) (Just [])
    Spec.assertEqWith s "two passes for each trigger" steps [(S.alice, Action.Pass), (S.bob, Action.Pass), (S.alice, Action.Pass), (S.bob, Action.Pass)]
    Spec.assertEqWith s "done once, and going all the way" (fmap (fmap (\pass -> (ShortcutPass.most pass, ShortcutPass.exhausted pass)) . fst) shortened) (Just [(1, False)])

  Spec.it s "CR 733.2a everyone passing to a later step leaves the game, and all that follows, exactly as passing by hand does" $ do
    attacking <- turns s registry ["Grizzly Bears"]
    quiet <- turns s registry []
    let alices step = StepBegan.MkStepBegan step S.alice
        bobs step = StepBegan.MkStepBegan step S.bob
        -- What follows the first time the step is reached, a whole turn of it.
        after to = take 30 . dropWhile ((/= to) . inStep)
        same start from to = let manual = after to (unfolding Nothing start) in Foldable.length manual == 30 && after to (unfolding (Just (from, to)) start) == manual
        fewer start from to = Foldable.length (takeWhile ((/= to) . inStep) (unfolding (Just (from, to)) start)) < Foldable.length (takeWhile ((/= to) . inStep) (unfolding Nothing start))
        check what start from to = do
          Spec.assertBool s (fewer start from to) (what <> ": as one proposal")
          Spec.assertBool s (same start from to) (what <> ": the same games")
    check "to the end of combat, the attacker still in it" attacking (alices (Phase.Combat CombatStep.DeclareAttackers)) (alices (Phase.Combat CombatStep.EndOfCombat))
    check "across the turn, after combat" attacking (alices Phase.PostcombatMain) (bobs (Phase.Beginning BeginningStep.Upkeep))
    check "past combat, with nothing to attack" quiet (alices Phase.PrecombatMain) (alices (Phase.Ending EndingStep.EndStep))

  Spec.it s "CR 733.2a everyone may pass to each later step up to where something but a pass comes next, and as far as that" $ do
    attacking <- turns s registry ["Grizzly Bears"]
    quiet <- turns s registry []
    let ends = fmap (fmap (\pass -> (ShortcutPass.upTo pass, ShortcutPass.exhausted pass)) . NonEmpty.toList . snd) . ahead Engine.playGame
        alices step = Just (StepBegan.MkStepBegan step S.alice)
        combat = Phase.Combat CombatStep.BeginningOfCombat
        upkeep = Just (StepBegan.MkStepBegan (Phase.Beginning BeginningStep.Upkeep) S.bob)
    Spec.assertEqWith s "up to declaring attackers" (ends attacking) (Just [(alices combat, False), (alices combat, True)])
    Spec.assertEqWith s "up to Bob's draw" (ends quiet) (Just (fmap (\step -> (alices step, False)) [combat, Phase.Combat CombatStep.DeclareAttackers, Phase.Combat CombatStep.EndOfCombat, Phase.PostcombatMain, Phase.Ending EndingStep.EndStep] <> [(upkeep, False), (upkeep, True)]))
    -- CR 500.11: with no upkeep, Bob's draw comes before anyone has priority.
    hub <- turns s registry ["Eon Hub"]
    Spec.assertEqWith s "up to a draw in a turn nobody has had priority in" (fmap (drop 4) (ends hub)) (Just (fmap ((,) (alices (Phase.Ending EndingStep.EndStep))) [False, True]))
    -- Nobody draws, so nothing but the step coming round again ends it.
    skipping <- turns s registry ["Dragon Appeasement"]
    appeasement <- S.printingOf s registry "Dragon Appeasement"
    let round' = ends (snd (S.addPermanent appeasement S.bob skipping))
    Spec.assertEqWith s "round to the same step, and no further" (fmap (fmap fst . take 1 . reverse) round') (Just [alices Phase.PrecombatMain])
    Spec.assertEqWith s "having no farther place to go" (fmap (Foldable.any snd) round') (Just False)
    -- Two damage a turn: Alice would die in her second upkeep from now.
    vortex <- S.printingOf s registry "Sulfuric Vortex"
    let burning = snd (S.addPermanent vortex S.bob (snd (S.addPermanent appeasement S.bob skipping)))
        dying = burning {GameState.players = Map.adjust (\player -> player {Player.life = 3}) S.alice (GameState.players burning)}
    Spec.assertEqWith s "not going round again to where the game ends" (fmap (fmap fst . take 1 . reverse) (ends dying)) (Just [alices Phase.PrecombatMain])
    -- As Relentless Assault adds them (CR 500.8).
    let twice = quiet {GameState.turn = (GameState.turn quiet) {TurnRegisters.remaining = Seq.fromList [combat, Phase.PostcombatMain] <> S.phasesAfter S.precombatMain}}
    Spec.assertEqWith s "the first of each name" (fmap (Foldable.length . filter (== (alices combat, False))) (ends twice)) (Just 1)

  -- CR 807.4c: the one marker of two players' game comes round with the turn.
  crossing "Ashnod's Altar, Melira and Kitchen Finks, once a turn of a Grand Melee's one marker" [Phase.PrecombatMain] (finks s registry >>= undrawn s registry >>= melee s registry) 1 2

  -- docs/decisions/what-the-other-running-turns-do-during-a-shortcut.md
  Spec.it s "CR 807.4b Presence of Gond and Intruder Alarm are repeated beside another running turn, which stands still" $ do
    loop <- gond s registry eightPlayers >>= melee s registry
    let run = playingOn Engine.playGame loop Map.empty
        asked = fmap gameOf (run (planned 1 []))
        taken = fmap gameOf (run (planned 1 [4]))
        tokens gs = Set.size (GameState.battlefield gs) - 3
    Spec.assertEqWith s "one token by hand, four by the shortcut" (fmap tokens asked, fmap tokens taken) (Just 1, Just 5)
    Spec.assertEqWith s "the other turn is in the step it was in" (fmap elsewhere taken) (fmap elsewhere asked)
    Spec.assertBool s (fmap (elsewhere . gameOf) (run (planned 5 [])) /= fmap elsewhere asked) "as it would not be by hand"

  Spec.it s "CR 807.4b a repeat beside another running turn names the objects it makes itself" $ do
    -- Without an upkeep step, the fifth player draws before Alice's token is made.
    hub <- S.printingOf s registry "Eon Hub"
    loop <- altar s registry eightPlayers >>= \combo -> melee s registry combo {board = snd (S.addPermanent hub (PlayerId.MkPlayerId 4) (board combo))}
    let taken = fmap gameOf (playingOn Engine.playGame loop Map.empty (planned 1 [4]))
        asked = fmap gameOf (playingOn Engine.playGame loop Map.empty (planned 1 []))
        made = Foldable.length . filter (\event -> case event of GameEvent.PermanentSacrificed {} -> True; _ -> False) . fmap LoggedEvent.event . Foldable.toList . Game.gameLog
    Spec.assertEqWith s "another turn makes an object before the token" (fmap (take 3 . between) asked) (Just [0, 0, 1])
    Spec.assertEqWith s "each token sacrificed" (fmap made asked, fmap made taken) (Just 1, Just 5)

  Spec.it s "CR 807.4b what a game logged since a moment is read in order, a turn that ended beside another's included" $ do
    let logged groups = Seq.fromList (fmap (\n -> LoggedEvent.MkLoggedEvent {LoggedEvent.group = EventGroup.MkEventGroup n, LoggedEvent.event = GameEvent.GameBegan, LoggedEvent.audience = Nothing}) groups)
        gs = Setup.emptyGame S.bothPlayers
        ended = PastTurn.MkPastTurn {PastTurn.activePlayers = [S.bob], PastTurn.events = logged [0, 2, 4], PastTurn.draws = Map.empty}
        now = gs {GameState.history = (GameState.history gs) {History.pastTurns = Seq.singleton ended}, GameState.turn = (GameState.turn gs) {TurnRegisters.events = logged [1, 3, 5]}}
    Spec.assertEqWith s "from the third" (fmap (EventGroup.unwrap . LoggedEvent.group) (Foldable.toList (Shortcut.loggedSince (EventGroup.MkEventGroup 2) now))) [2, 3, 4, 5]

  Spec.it s "CR 733.2b only where they have priority on the shortcut's stack does a player stop it, whatever priority they have on another" $ do
    let seat = PlayerId.MkPlayerId
    loop <- gond s registry eightPlayers >>= lightning s registry S.bob >>= lightning s registry (seat 4) >>= melee s registry
    let run stops = playingOn Engine.playGame loop stops (planned 1 [2])
        stoppable = fmap (fmap (\(pid, _, points) -> (pid, not (Foldable.null points))) . reviews . planOf) (run Map.empty)
        stopped = run (Map.singleton S.bob (at 2 2))
    Spec.assertEqWith s "all are asked, in turn order" stoppable (Just (fmap (\n -> (seat n, n == 1)) [1 .. 7]))
    Spec.assertEqWith s "Bob acts, and may not pass" (fmap (fmap (Foldable.elem Action.Pass)) (stopped >>= menuOf)) (Just (S.bob, False))
    Spec.assertEqWith s "with one repeat done and an ability on his stack" (fmap ((\gs -> (Set.size (GameState.battlefield gs) - 5, Foldable.length (stackOf gs))) . gameOf) stopped) (Just (2, 1))

  Spec.it s "CR 807.4b a pass through several steps is repeated beside another running turn" $ do
    gs <- fmap snd (staged s registry eightPlayers ["Savage Ventmaw", "Aggravated Assault"])
    attacking <- ventmaw s registry [] []
    loop <- melee s registry attacking {board = gs}
    let run = visiting [Phase.PostcombatMain] loop Map.empty
        asked = fmap gameOf (run (planned 1 [0]))
        taken = fmap gameOf (run (planned 1 [2]))
        life = fmap Player.life . Map.lookup S.bob . GameState.players
    Spec.assertEqWith s "the other turn is in the step it was in" (fmap elsewhere taken) (fmap elsewhere asked)
    Spec.assertEqWith s "two more combats" (liftA2 (liftA2 (-)) (fmap life asked) (fmap life taken)) (Just (Just 8))

  Spec.it s "CR 807.4d everyone passes to the end of a turn beside another, and it goes on from there" $ do
    (_, gs) <- staged s registry eightPlayers []
    loop <- gond s registry eightPlayers >>= \combo -> melee s registry combo {board = gs}
    let ending = StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice
        found = ahead Engine.playGame (board loop)
        there = StepBegan.MkStepBegan S.precombatMain S.alice
        played = drop 1 (unfolding (Just (there, ending)) (board loop))
        turnsSeen = ListUtils.nubOrd (fmap (TurnRegisters.activePlayer . GameState.turn) (take 200 played))
    Spec.assertEqWith s "no place past Alice's turn, which the next can't follow yet" (fmap (Set.fromList . Maybe.mapMaybe (fmap StepBegan.player . ShortcutPass.upTo) . NonEmpty.toList . snd) found) (Just (Set.singleton S.alice))
    Spec.assertEqWith s "her end step is one" (fmap (Foldable.elem (Just ending) . fmap ShortcutPass.upTo . snd) found) (Just True)
    Spec.assertEqWith s "then the turns go on in order" (take 4 turnsSeen) (fmap PlayerId.MkPlayerId [0, 4, 1, 5])

  Spec.it s "CR 807.4c everyone passes into the next turn of a marker beside another, which goes on from there" $ do
    let seat = PlayerId.MkPlayerId
        upkeep = Phase.Beginning BeginningStep.Upkeep
        passingTo pid = unfolding (Just (StepBegan.MkStepBegan S.precombatMain S.alice, StepBegan.MkStepBegan upkeep pid))
        -- How often this player's upkeep began, once their turn is at its main
        -- phase.
        upkeeps pid gss = do
          gs <- Foldable.find ((== StepBegan.MkStepBegan S.precombatMain pid) . inStep) gss
          pure (Foldable.length (filter ((== GameEvent.StepBegan (StepBegan.MkStepBegan upkeep pid)) . LoggedEvent.event) (Foldable.toList (Game.gameLog gs))))
        staging players = do
          (_, gs) <- staged s registry players []
          loop <- gond s registry players
          fmap board (melee s registry loop {board = gs})
    -- Of nine players, the fifth passes her marker on while the first's turn runs.
    nine <- staging (fmap seat (1 NonEmpty.:| [2, 3, 4, 0, 5, 6, 7, 8]))
    Spec.assertEqWith s "the next player's upkeep begins once" (upkeeps (seat 5) (passingTo (seat 5) nine)) (Just 1)
    -- Of eight, the sixth waits with a marker for the first's turn to end.
    eight <- staging eightPlayers
    let waiting = eight {GameState.turnMarkers = fmap (\m -> if TurnMarker.number m == 2 then m {TurnMarker.holder = seat 5} else m) (GameState.turnMarkers eight)}
        played = passingTo S.bob waiting
    Spec.assertEqWith s "Bob's upkeep begins once" (upkeeps S.bob played) (Just 1)
    Spec.assertEqWith s "beside the turn that waited" (take 2 (ListUtils.nubOrd (fmap (TurnRegisters.activePlayer . GameState.turn) played))) [S.bob, seat 5]

  Spec.it s "CR 807.4b in a Grand Melee of one marker everyone may pass as far as in any game" $ do
    found <- wardens s registry Limits.standard
    let marker = TurnMarker.MkTurnMarker {TurnMarker.number = 1, TurnMarker.holder = S.alice, TurnMarker.underWay = True, TurnMarker.owesTurn = False, TurnMarker.removals = 0, TurnMarker.lapsed = False}
        offered marked = do
          MkPassing gs _ _ <- found
          (_, places) <- ahead Engine.priorityRounds gs {GameState.turnMarkers = marked}
          pure (fmap ShortcutPass.upTo (NonEmpty.toList places))
    Spec.assertEqWith s "a later step elsewhere" (fmap (Foldable.any Maybe.isJust) (offered [])) (Just True)
    Spec.assertEqWith s "the same places" (offered [marker]) (offered [])

  Spec.it s "everyone passes no more often than the host lets a pass repeat" $ do
    once <- wardens s registry Limits.standard {Limits.repeats = 1}
    never <- wardens s registry Limits.standard {Limits.repeats = 0}
    let ended = fmap (passed 0 Action.PassAhead) once
    Spec.assertEqWith s "one trigger left, and said so" (fmap (Bifunctor.bimap (fmap ShortcutPass.exhausted) (Foldable.length . stackOf)) ended) (Just ([True], 1))
    Spec.assertEqWith s "no limit, no offer" (fmap (\(MkPassing _ menu _) -> Foldable.elem Action.PassAhead menu) never) (Just False)

  Spec.it s "CR 733.2a a player whose own pass would show a hidden card is asked again, without the offer" $ do
    found <- triggered s registry Limits.standard ["Altar of the Brood"]
    let -- Each of Bob's menus, his first answered with the proposal.
        menus :: Program.Program (Asked.Asked GameState.GameState) ((), GameState.GameState) -> [(Bool, GameState.GameState)]
        menus program = case program of
          Program.Return _ -> []
          Program.Then asked _ k -> case Asked.prompt asked of
            Prompt.ChooseAction _ pid menu
              | pid /= S.bob -> menus (k Action.Pass)
              | Foldable.elem Action.PassAhead menu -> (True, Asked.game asked) : menus (k Action.PassAhead)
              | otherwise -> [(False, Asked.game asked)]
            Prompt.ProposeShortcut {} -> []
            prompt -> menus (k (S.identityAnswer prompt))
        bobs = foldMap (\(MkPassing _ _ k) -> menus (k Action.Pass)) found
    Spec.assertEqWith s "offered, then not" (fmap fst (take 2 bobs)) [True, False]
    Spec.assertEqWith s "with nothing milled" (fmap (Foldable.length . stackOf . snd) (take 2 bobs)) [1, 1]

  Spec.it s "CR 104.4b a proposal that everyone passes is offered on a menu of Pass alone, and counts as no choice" $ do
    found <- wardens s registry Limits.standard
    let tally = Bookkeeping.sinceQuestion . GameState.bookkeeping
    Spec.assertEqWith s "the menu" (fmap (\(MkPassing _ menu _) -> filter (\action -> action == Action.Pass || action == Action.PassAhead) menu) found) (Just [Action.Pass, Action.PassAhead])
    Spec.assertBool s (fmap (tally . snd . passed 0 Action.PassAhead) found == fmap (tally . snd . passed 3 Action.Pass) found) "the same tally of mandatory actions"

  Spec.it s "CR 733.2b each other player reviews in turn order, seeing what the last one shortened" $ do
    loop <- gond s registry S.threePlayers >>= lightning s registry S.bob >>= lightning s registry S.carol
    let later = playing loop (Map.fromList [(S.bob, at 2 2)]) (planned 1 [3])
        sooner = playing loop (Map.fromList [(S.bob, at 2 2), (S.carol, at 1 3)]) (planned 1 [3])
        -- A pass is Alice's activation, then a pass by each player for the
        -- ability and again for the Alarm's trigger.
        points n = [at n 2, at n 5]
        carols n = [at n 3, at n 6]
        asked :: Maybe Standing -> Maybe [(PlayerId.PlayerId, Maybe (PlayerId.PlayerId, ShortcutPoint.ShortcutPoint), [ShortcutPoint.ShortcutPoint])]
        asked = fmap (fmap (\(pid, proposal, stoppable) -> (pid, ShortcutProposal.stopped proposal, stoppable)) . reviews . planOf)
    Spec.assertEqWith s "Bob, then Carol up to where Bob stopped it" (asked later) (Just [(S.bob, Nothing, foldMap points [1, 2, 3]), (S.carol, Just (S.bob, at 2 2), carols 1)])
    Spec.assertEqWith s "Bob's stop stands" (fmap fst (later >>= menuOf)) (Just S.bob)
    Spec.assertEqWith s "unless Carol's is sooner" (fmap fst (sooner >>= menuOf)) (Just S.carol)

  Spec.it s "CR 733.2b a player who could only pass is asked, and can only accept" $ do
    loop <- gond s registry S.bothPlayers
    let asked = playing loop Map.empty (planned 1 [2])
    Spec.assertEqWith s "Bob's points" (fmap (fmap (\(pid, _, points) -> (pid, points)) . reviews . planOf) asked) (Just [(S.bob, [])])

  Spec.it s "CR 733.2b a player stops a shortcut before a choice of theirs though another has priority there, and nobody is barred from passing" $ do
    loop <- gond s registry S.threePlayers >>= champion s registry
    let stopped = playing loop (Map.singleton S.bob (at 1 6)) (planned 1 [2])
        -- A pass is Alice's activation, then a pass by each player for the
        -- ability, the Champion's trigger and the Alarm's.
        played :: Program.Program (Asked.Asked GameState.GameState) a -> Int -> Maybe GameState.GameState
        played program n = case program of
          Program.Return _ -> Nothing
          Program.Then asked _ k -> case Asked.prompt asked of
            Prompt.ChooseAction _ pid menu
              | n == 0 -> Just (Asked.game asked)
              | pid == S.alice, Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked))), Just (action, _) <- activation menu -> played (k action) (n - 1)
              | otherwise -> played (k Action.Pass) (n - 1)
            prompt -> played (k (Maybe.fromMaybe (S.identityAnswer prompt) (answering loop (Asked.game asked) prompt))) n
        -- Where Bob, then Carol, may stop it.
        places = fmap (fmap (\(pid, _, points) -> (pid, points)) . reviews . planOf) stopped
        taken = resumed loop S.carol (at 1 6)
    Spec.assertEqWith s "Bob's points, then Carol's" places (Just [(S.bob, [at 1 6, at 2 6]), (S.carol, [])])
    Spec.assertEqWith s "Carol is to act, and may pass" (fmap (\(pid, may, _) -> (pid, may)) taken) (Just (S.carol, True))
    Spec.assertBool s (fmap (\(_, _, gs) -> gs) taken == played (programOf (board loop) Engine.priorityRounds) 16) "the same game state"

  Spec.it s "CR 733.2c a player who stops a shortcut where they choose something later may pass there, whatever else they could do" $ do
    loop <- gond s registry S.bothPlayers >>= champion s registry >>= lightning s registry S.bob
    let acting point = fmap (\(pid, may, _) -> (pid, may)) (resumed loop S.bob point)
    Spec.assertEqWith s "as the Champion's trigger is to resolve, then as the ability is" (acting (at 1 4), acting (at 1 2)) (Just (S.bob, True), Just (S.bob, False))

  Spec.it s "CR 733.2c Pass stays off the menu after a reversed action, and is never read into an answer" $ do
    loop <- gond s registry S.bothPlayers >>= lightning s registry S.bob
    let -- Bob's menus from where he stopped it, his Bolt first left unpaid
        -- (CR 734.1), then his passes, which he isn't offered.
        menus :: Int -> Program.Program (Asked.Asked GameState.GameState) a -> [[Action.Action]]
        menus n program = case program of
          Program.Return _ -> []
          Program.Then asked _ k -> case Asked.prompt asked of
            _ | n == 4 -> []
            Prompt.ChooseAction _ pid menu
              | pid /= S.bob -> menus n (k Action.Pass)
              | otherwise -> menu : menus (n + 1) (k (if n == 0 then Maybe.fromMaybe Action.Pass (casting menu) else Action.Pass))
            Prompt.ChooseManaSource {} | n == 1 -> menus n (k Nothing)
            prompt -> menus n (k (S.identityAnswer prompt))
        casting menu = Maybe.listToMaybe $ do
          action@Action.Cast {} <- menu
          pure action
        bobs = foldMap (\standing -> menus 0 (programOf (gameOf standing) (Engine.priorityDecisions (stoppedBy S.bob) Nothing))) (playing loop (Map.singleton S.bob (at 1 2)) (planned 1 [1]))
        offers = fmap (Foldable.elem Action.Pass) bobs
    Spec.assertEqWith s "Pass on each menu: the first, after the reversal, after the action read into his pass" (take 3 offers) [False, False, True]

  Spec.it s "a game kept as its answers replays through a shortcut, over the wire's encoding" $ do
    loop <- gond s registry S.bothPlayers
    let kept :: Bool -> Program.Program (Asked.Asked GameState.GameState) a -> [R.Reply]
        kept proposed program = case program of
          Program.Return _ -> []
          Program.Then asked _ k ->
            let prompt = Asked.prompt asked
                answered answer onward = Protocol.encodeAnswer prompt answer : kept onward (k answer)
             in case prompt of
                  -- Everyone passing once, where a repeat's proposal follows.
                  Prompt.ChooseAction _ pid menu
                    | not proposed, pid == S.alice, not (Foldable.null (stackOf (Asked.game asked))), Foldable.elem Action.PassAhead menu -> answered Action.PassAhead proposed
                    | proposed || pid /= S.alice || not (Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked)))) -> answered Action.Pass proposed
                    | Foldable.elem Action.RepeatPass menu -> answered Action.RepeatPass proposed
                    | otherwise -> answered (maybe Action.Pass fst (activation menu)) proposed
                  Prompt.ProposeShortcut _ _ (pass NonEmpty.:| _) -> let most = ShortcutPass.most pass in answered (Just (ShortcutRepeat.MkShortcutRepeat 0 (min 3 most))) (most > 1)
                  _ -> answered (S.identityAnswer prompt) proposed
        again :: [R.Reply] -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState) -> Maybe GameState.GameState
        again replies program = case (program, replies) of
          (Program.Return (_, gs), []) -> Just gs
          (Program.Then asked _ k, reply : rest) -> either (const Nothing) (again rest . k) (Protocol.decodeAnswer (Asked.prompt asked) reply)
          _ -> Nothing
        window = programOf (board loop) Engine.priorityRounds
        given = kept False window
        replayed = again given window
        proposal times = Protocol.encodeAnswer (Prompt.ProposeShortcut (Decider.MkDecider S.alice) S.alice (NonEmpty.singleton (ShortcutPass.MkShortcutPass (NonEmpty.singleton (ShortcutStep.MkShortcutStep S.alice Action.Pass (StepBegan.MkStepBegan Phase.PrecombatMain S.alice) Nothing [])) Nothing times False))) (Just (ShortcutRepeat.MkShortcutRepeat 0 times))
    Spec.assertEqWith s "everyone passing, then three repeats" (filter (\reply -> Foldable.elem reply (fmap proposal [1, 3])) given) (fmap proposal [1, 3])
    -- Two of the board's three, and four tokens.
    Spec.assertEqWith s "objects at the end" (fmap (Map.size . GameState.objects) replayed) (Just (Map.size (GameState.objects (board loop)) + 4))
