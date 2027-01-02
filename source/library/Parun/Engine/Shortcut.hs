{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | CR 733.2: a shortcut that repeats a pass of a loop just played, or one that
-- passes priority up to a later place (`passing`). Each decision at priority is
-- recorded as it is made; a player whose latest pass would repeat may propose
-- repeating it, and each other player may shorten that. The repeats are
-- `Parun.Engine.Engine.priorityDecision` run on the answers recorded, and
-- taking the shortcut is adopting the state one of them reached.
--
-- Reads what was answered and what the log says happened, never which cards did
-- it. A pass it can't tell is safe to repeat is not offered.
module Parun.Engine.Shortcut where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.KindOf as KindOf
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.Offered as Offered
import qualified Parun.Engine.Picked as Picked
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.History as History
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PlayedDecision as PlayedDecision
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PriorityWindow as PriorityWindow
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.Response as Response
import qualified Parun.Types.RestartSignal as RestartSignal
import qualified Parun.Types.ShortcutAnswer as ShortcutAnswer
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.StackTop as StackTop
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | The snapshot one priority decision hands the next
-- (Parun.Engine.Engine.priorityDecision).
type Handed = Maybe Snapshot.Snapshot

-- | One priority decision, offering no shortcut of its own.
type Deciding = Handed -> LoopTrail.LoopTrail -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)

-- Recording -------------------------------------------------------------------

-- | What one decision was asked and answered.
data Heard = MkHeard
  { -- | What the player with priority chose.
    action :: Maybe Action.Action,
    -- | Each answer, latest first; none once `repeatable` is False.
    answers :: [ShortcutAnswer.ShortcutAnswer],
    -- | Whether every answer can be given again: no concession, nothing
    -- random or looked up, and nothing one player answered for another.
    repeatable :: Bool
  }

-- | Run a decision, also handing back what it was asked. Forced as it goes,
-- since a decision can hold a whole subgame (CR 730).
hearing :: Game.Type.Game a -> Game.Type.Game (a, Heard)
hearing decided =
  let go :: Heard -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState) -> Program.Program (Asked.Asked GameState.GameState) ((a, Heard), GameState.GameState)
      go heard program = case program of
        Program.Return (a, gs) -> Program.Return ((a, heard {answers = reverse (answers heard)}), gs)
        -- A player leaving is no answer to give again.
        Program.Then question again k -> Program.Then question (Program.rerun (go heard {answers = [], repeatable = False}) again) (\answer -> let next = hear (Asked.game question) (Asked.prompt question) answer heard in seq next (go next (k answer)))
   in State.StateT (go MkHeard {action = Nothing, answers = [], repeatable = True} . State.runStateT decided)

hear :: GameState.GameState -> Prompt.Prompt r -> r -> Heard -> Heard
hear gs prompt answer heard =
  let unrepeatable = heard {answers = [], repeatable = False}
      keep = case AskedOf.subjectOf prompt of
        Just pid -> let given = ShortcutAnswer.MkShortcutAnswer pid (KindOf.promptKindOf prompt) (Replay.encode prompt answer) (Picked.picked gs prompt answer) in seq given heard {answers = given : answers heard}
        Nothing -> unrepeatable
      own = maybe False ((== AskedOf.subjectOf prompt) . Just) (AskedOf.deciderOf prompt)
   in case prompt of
        Prompt.Concede _ -> case answer of
          Concession.Continues -> heard
          Concession.Concedes -> unrepeatable
        Prompt.ChooseAction {}
          | Maybe.isNothing (action heard) ->
              let noted = if repeatable heard && (own || answer == Action.Pass) then keep else unrepeatable
               in noted {action = Just answer}
        _
          | not (repeatable heard) -> heard
          | own, checkable prompt answer -> keep
          | otherwise -> unrepeatable

-- | Whether Offered.withinOffer can tell that an answer still fits its prompt.
-- It passes these unread, leaving a misfit to the engine's own fallback, which
-- would make the player's choice for them.
checkable :: Prompt.Prompt r -> r -> Bool
checkable prompt answer = case prompt of
  Prompt.ArrangeGraveyardCards {} -> answer == GraveyardArrangement.AnyOrder
  Prompt.AllocateDamage {} -> False
  Prompt.AdjustDieRoll {} -> False
  Prompt.SwapDieRoll {} -> False
  Prompt.ChooseClash {} -> False
  Prompt.ChooseReadAheadChapter {} -> False
  _ -> True

-- | What a shortcut can repeat once a decision is made, from the state it
-- began in and the one it left. Nothing older than a decision that can't be
-- repeated can be either, a pass running up to now, so such a decision empties
-- the record.
playedAfter :: GameState.GameState -> GameState.GameState -> LoopTrail.LoopTrail -> Heard -> Seq.Seq PlayedDecision.PlayedDecision
playedAfter before after was heard = Maybe.fromMaybe Seq.empty $ do
  holder <- TurnRegisters.priority (GameState.turn before)
  chosen <- action heard
  -- CR 734.1: a reversed action never happened. A mana ability of it can
  -- stand, so it is no pass to repeat either.
  Monad.guard (repeatable heard && Map.notMember holder (Bookkeeping.undone (GameState.bookkeeping after)))
  Monad.guard (predictable before after)
  let decision = decidedAt before after holder chosen (answers heard)
  pure (seq decision (LoopTrail.played was |> decision))

-- | The same once the game has gone on toward the next priority window from
-- there, as a step ends or begins: what was asked then belongs to the decision
-- before it, the last place a player had priority.
crossed :: GameState.GameState -> GameState.GameState -> Heard -> Seq.Seq PlayedDecision.PlayedDecision -> Seq.Seq PlayedDecision.PlayedDecision
crossed before after heard played = case Seq.viewr played of
  earlier Seq.:> latest
    | repeatable heard && predictable before after ->
        let begun = Maybe.mapMaybe (stepBegun . LoggedEvent.event) (Foldable.toList (loggedSince (nextGroup before) after))
            given = PlayedDecision.answers latest <> answers heard
            steps = PlayedDecision.entered latest <> begun
            -- Whole, as a thunk of either would hold the states.
            next = latest {PlayedDecision.answers = given, PlayedDecision.entered = steps, PlayedDecision.made = PlayedDecision.made latest + madeBetween before after}
         in seq (Foldable.length given + Foldable.length steps) (seq next (earlier |> next))
  _ -> Seq.empty

stepBegun :: GameEvent.GameEvent -> Maybe StepBegan.StepBegan
stepBegun event = case event of
  GameEvent.StepBegan at -> Just at
  _ -> Nothing

-- | A decision's window with its trail noting what it was (`playedAfter`). A
-- shortcut's own decision is none: it left the trail as the repeats do.
record :: GameState.GameState -> GameState.GameState -> LoopTrail.LoopTrail -> Heard -> PriorityWindow.PriorityWindow -> PriorityWindow.PriorityWindow
record before after was heard window = case (window, TurnRegisters.priority (GameState.turn before)) of
  (PriorityWindow.Open left, Just holder)
    | not (Foldable.any proposes (action heard)) ->
        let played = playedAfter before after was heard
            -- CR 733.2c: shortening a shortcut asks for one other choice, made
            -- once an action stands, a mana ability kept from a reversed one
            -- included (CR 605.3a).
            stopping = case LoopTrail.stopping was of
              Just (pid, _) | pid == holder && Maybe.isJust (action heard) && not (reversedWhole before after pid) -> Nothing
              other -> other
         in seq played (PriorityWindow.Open left {LoopTrail.played = played, LoopTrail.stopping = stopping, LoopTrail.impassable = False})
  _ -> window

-- | A decision made at `before`, leaving `after`: who had priority, what they
-- chose and every answer given.
decidedAt :: GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> Action.Action -> [ShortcutAnswer.ShortcutAnswer] -> PlayedDecision.PlayedDecision
decidedAt before after holder chosen given =
  PlayedDecision.MkPlayedDecision
    { PlayedDecision.holder = holder,
      PlayedDecision.action = chosen,
      PlayedDecision.during = stepOf before,
      PlayedDecision.top = topOf before,
      PlayedDecision.answers = given,
      PlayedDecision.nextObject = nextObject before,
      PlayedDecision.made = madeBetween before after,
      PlayedDecision.logged = nextGroup before,
      PlayedDecision.entered = []
    }

-- | The step a game is in, and whose turn.
stepOf :: GameState.GameState -> StepBegan.StepBegan
stepOf gs = StepBegan.MkStepBegan (TurnRegisters.phase (GameState.turn gs)) (TurnRegisters.activePlayer (GameState.turn gs))

-- | Whether nothing between two states of a game was `unpredictable`, in the
-- logs of any turns ended between them too.
predictable :: GameState.GameState -> GameState.GameState -> Bool
predictable before after = not (Foldable.any (unpredictable . LoggedEvent.event) (loggedSince (nextGroup before) after))

-- | The answers of a decision besides what its player did with priority.
choicesOf :: PlayedDecision.PlayedDecision -> [ShortcutAnswer.ShortcutAnswer]
choicesOf decision =
  let (before, taken) = break ((== PromptKind.ChooseAction) . ShortcutAnswer.kind) (PlayedDecision.answers decision)
   in before <> drop 1 taken

-- | Whether an action proposes a shortcut, which is no game choice itself.
proposes :: Action.Action -> Bool
proposes chosen = chosen == Action.RepeatPass || chosen == Action.PassAhead

-- | Whether CR 734.1 reversed the action `pid` took on `before` -- noted in
-- Bookkeeping.undone -- with no mana ability it activated kept.
reversedWhole :: GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> Bool
reversedWhole before after pid =
  let activations = Seq.length . TurnRegisters.activationsThisTurn . GameState.turn
   in Map.member pid (Bookkeeping.undone (GameState.bookkeeping after)) && activations after == activations before

-- | The group a game's next event is logged in.
nextGroup :: GameState.GameState -> EventGroup.EventGroup
nextGroup = Bookkeeping.nextEventGroup . GameState.bookkeeping

-- | What a game has logged from a group on, its finished turns' included, in
-- order. Read by group, since a Grand Melee turn ending beside another moves its
-- events ahead of the other's in Game.gameLog.
loggedSince :: EventGroup.EventGroup -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
loggedSince from gs =
  Turn.mergedOn
    LoggedEvent.group
    ( fmap
        (Seq.takeWhileR ((from <=) . LoggedEvent.group))
        (fmap PastTurn.events (Foldable.toList (History.pastTurns (GameState.history gs))) <> fmap TurnRegisters.events (Turn.runningRegisters gs))
    )

topOf :: GameState.GameState -> Maybe StackTop.StackTop
topOf gs = do
  oid <- Maybe.listToMaybe (PlayerEffect.resolutionOrder gs)
  -- Forced, as a thunk of it would hold the state.
  if Game.isAbility oid gs
    then let source = Game.abilitySourceOf oid gs in seq source (Just (StackTop.Ability source))
    else Just (StackTop.Spell oid)

nextObject :: GameState.GameState -> ObjectId.ObjectId
nextObject = Bookkeeping.nextObjectId . GameState.bookkeeping

-- | How many object ids were handed out between two states of a game.
madeBetween :: GameState.GameState -> GameState.GameState -> Word.Word64
madeBetween before after = ObjectId.unwrap (nextObject after) - ObjectId.unwrap (nextObject before)

-- | Whether an event shows a hidden card or a random result, which no repeat
-- can count on (docs/decisions/which-loops-a-shortcut-can-repeat.md).
unpredictable :: GameEvent.GameEvent -> Bool
unpredictable event = case event of
  GameEvent.Moved moved -> ZoneChange.from (Moved.change moved) == Zone.Library
  GameEvent.CardArrived change -> ZoneChange.from change == Zone.Library
  GameEvent.Milled {} -> True
  GameEvent.Drew {} -> True
  GameEvent.Revealed {} -> True
  GameEvent.KeptDrawUnrevealed {} -> True
  GameEvent.Looked {} -> True
  GameEvent.Voted {} -> True
  GameEvent.VoteFinished {} -> True
  GameEvent.ChoseSecretly {} -> True
  GameEvent.ChoiceRevealed {} -> True
  GameEvent.TurnedFaceUp {} -> True
  GameEvent.TurnedUpOffDeck {} -> True
  GameEvent.ManifestedDread {} -> True
  GameEvent.DieResultSettled {} -> True
  GameEvent.RolledToVisit {} -> True
  GameEvent.PlanarDieRolled {} -> True
  GameEvent.CoinFlipped {} -> True
  GameEvent.PickedToChooseStarter {} -> True
  GameEvent.PlayerActed acted -> hides (PlayerActed.action acted)
  GameEvent.CountedAct counted -> hides (CountedAct.action counted)
  GameEvent.DamageDealt {} -> False
  GameEvent.DamagePrevented {} -> False
  GameEvent.Regenerated {} -> False
  GameEvent.StepBegan {} -> False
  GameEvent.SpellCast {} -> False
  GameEvent.SpellCopied {} -> False
  GameEvent.AbilityPutOntoStack {} -> False
  GameEvent.BecameMonarch {} -> False
  GameEvent.TookInitiative {} -> False
  GameEvent.Discarded {} -> False
  GameEvent.AttackerDeclared {} -> False
  GameEvent.BecameAttacked {} -> False
  GameEvent.AttackersDeclared {} -> False
  GameEvent.BandDeclared {} -> False
  GameEvent.BecameBlocking {} -> False
  GameEvent.AttackerBlocked {} -> False
  GameEvent.AttackerUnblocked {} -> False
  GameEvent.BlocksDeclared {} -> False
  GameEvent.Announced {} -> False
  GameEvent.SpellCountered {} -> False
  GameEvent.AbilityCountered {} -> False
  GameEvent.LifeLost {} -> False
  GameEvent.LifeGained {} -> False
  GameEvent.AbilityActivated {} -> False
  GameEvent.CountersPut {} -> False
  GameEvent.PlayerCountersPut {} -> False
  GameEvent.PlayerCountersRemoved {} -> False
  GameEvent.CountersRemoved {} -> False
  GameEvent.HalfUnlocked {} -> False
  GameEvent.Transformed {} -> False
  GameEvent.BecameDesignated {} -> False
  GameEvent.Mentored {} -> False
  GameEvent.Exploited {} -> False
  GameEvent.Convoked {} -> False
  GameEvent.BecameCrewed {} -> False
  GameEvent.TappedForKeyword {} -> False
  GameEvent.Enlisted {} -> False
  GameEvent.PermanentSacrificed {} -> False
  GameEvent.AbilityTriggered {} -> False
  GameEvent.ControlChanged {} -> False
  GameEvent.VentureMarkerEntered {} -> False
  GameEvent.BecameTarget {} -> False
  GameEvent.BecameAttached {} -> False
  GameEvent.BecameUnattached {} -> False
  GameEvent.LeftTheGame {} -> False
  GameEvent.ArrivedUnseen {} -> True
  GameEvent.LostTheGame {} -> False
  GameEvent.LandPlayed {} -> False
  GameEvent.Instructed {} -> False
  GameEvent.CommittedCrime {} -> False
  GameEvent.Expended {} -> False
  GameEvent.CostAnswered {} -> False
  GameEvent.ChaosEnsued {} -> False
  GameEvent.DaytimeChanged {} -> False
  GameEvent.GameBegan -> False
  GameEvent.ClassLevelSet {} -> False
  GameEvent.TrackerChanged {} -> False
  GameEvent.Plotted {} -> False
  GameEvent.BecameTapped {} -> False
  GameEvent.TappedToPay {} -> False
  GameEvent.BecameUntapped {} -> False
  GameEvent.TappedForMana {} -> False
  GameEvent.ManaAdded {} -> False
  GameEvent.ManaAbilityResolved {} -> False
  GameEvent.ActivatedAbilityResolved {} -> False
  GameEvent.TriggeredAbilityResolved {} -> False
  GameEvent.TriggeredAbilityFinished {} -> False
  GameEvent.Resolving _ -> False
  GameEvent.PermanentActed {} -> False
  GameEvent.StickerPut {} -> False
  GameEvent.MulliganDeclared {} -> False
  GameEvent.StartingPlayerDetermined {} -> False

-- | `unpredictable` for what a player did.
hides :: PlayerAction.PlayerAction -> Bool
hides acted = case acted of
  PlayerAction.Scry -> True
  PlayerAction.Surveil -> True
  PlayerAction.RollDice -> True
  PlayerAction.OpenAttraction -> True
  PlayerAction.Shuffle -> True
  PlayerAction.Discover -> True
  PlayerAction.ScryToBottom -> True
  PlayerAction.SearchLibrary -> True
  PlayerAction.Clash -> True
  PlayerAction.WinClash -> True
  PlayerAction.Planeswalk -> True
  PlayerAction.FlipCoin -> True
  PlayerAction.DiscardAtRandom -> True
  PlayerAction.SelectTargetAtRandom -> True
  PlayerAction.ChooseModeAtRandom -> True
  PlayerAction.Seek -> True
  PlayerAction.Proliferate -> False
  PlayerAction.ClaimPrize -> False
  PlayerAction.LoseUnspentMana -> False
  PlayerAction.GainCardAdvantage -> False
  PlayerAction.Donate -> False
  PlayerAction.TemptedByRing -> False
  PlayerAction.Blight -> False
  PlayerAction.Forage -> False
  PlayerAction.Foretell -> False
  PlayerAction.CollectEvidence -> False
  PlayerAction.GiveGift -> False
  PlayerAction.Earthbend -> False
  PlayerAction.Waterbend -> False
  PlayerAction.Airbend -> False
  PlayerAction.Firebend -> False
  PlayerAction.CompleteDungeon -> False
  PlayerAction.Investigate -> False
  PlayerAction.Conjure -> False

-- Repeating -------------------------------------------------------------------

-- | A place where a player has priority, which is where a shortcut may end (CR
-- 733.2a): the game there, and what its decision is handed.
data Moment = MkMoment
  { game :: GameState.GameState,
    trail :: LoopTrail.LoopTrail,
    handed :: Handed
  }

-- | One decision of a repeat.
data Turning = MkTurning
  { -- | Where the game stood as it began.
    began :: Moment,
    -- | What its player did with priority, where that isn't the proposer and
    -- they could have done anything else.
    instead :: Maybe Action.Action,
    -- | Who answered a question besides that one.
    chose :: Set.Set PlayerId.PlayerId
  }

-- | One repeat of a pass: each of its decisions, and where it leaves the game.
-- Its moments are kept without what they are handed, a projection of the whole
-- board apiece; the next repeat is played from what `lap` answers beside it.
data Lap = MkLap
  { turnings :: NonEmpty.NonEmpty Turning,
    end :: Moment
  }

-- | A pass played that repeats at least once: its decisions, and each repeat
-- after now, for as long as it repeats. Lazy, so a repeat nobody asks for is
-- never run.
data Pass = MkPass
  { decisions :: NonEmpty.NonEmpty PlayedDecision.PlayedDecision,
    -- | The pass before it, where it names an object that one made
    -- (`passBefore`).
    preceding :: Maybe (NonEmpty.NonEmpty PlayedDecision.PlayedDecision),
    -- | The step it ends in, if a later one.
    upTo :: Maybe StepBegan.StepBegan,
    laps :: NonEmpty.NonEmpty Lap
  }

-- | How many starts of a pass are tried, newest first: a bound on the work
-- one menu can do.
starts :: Int
starts = 10

-- | The passes `pid` could repeat from `now`, on whose menu are `actions`,
-- newest start first (CR 733.2a). A pass runs from an earlier action of theirs
-- up to now, whatever the others chose in it, and through whatever steps, from
-- one of the same name and the same player's turn
-- (docs/decisions/which-loops-a-shortcut-can-repeat.md).
--
-- A sequence nobody has played yet is not implemented (#16287).
--
-- In a Grand Melee (CR 807.4b) a pass is one turn's decisions alone, and the
-- turns beside it stand still as it is repeated
-- (docs/decisions/what-the-other-running-turns-do-during-a-shortcut.md).
passes :: Deciding -> PlayerId.PlayerId -> [Action.Action] -> Moment -> [Pass]
passes deciding pid actions now =
  let played = LoopTrail.played (trail now)
      begins decision = PlayedDecision.holder decision == pid && PlayedDecision.action decision /= Action.Pass && PlayedDecision.during decision == stepOf (game now)
      offered = mostRepeats (game now) > 0 && fmap fst (LoopTrail.stopping (trail now)) /= Just pid
   in do
        Monad.guard offered
        start <- take starts (Seq.findIndicesR begins played)
        Just pass@(first NonEmpty.:| _) <- [NonEmpty.nonEmpty (Foldable.toList (Seq.drop start played))]
        let earlier = Seq.take start played
            repeating before = do
              Monad.guard (Foldable.elem (Identity.runIdentity (ObjectIds.action (Identity.Identity . renamed before pass now) (PlayedDecision.action first))) actions)
              repeated <- NonEmpty.nonEmpty (List.unfoldr (lap deciding pid before pass) now)
              pure MkPass {decisions = pass, preceding = before, upTo = Nothing, laps = repeated}
        take 1 (Maybe.mapMaybe repeating (Nothing : fmap Just (Maybe.maybeToList (passBefore earlier pass))))

-- | The host's limit on the repeats one shortcut makes.
mostRepeats :: GameState.GameState -> Natural.Type.Natural
mostRepeats = Limits.repeats . MatchScope.limits . GameState.match

-- | The pass before `pass`, if `earlier`, the decisions up to `pass`, ends in
-- one that handed out object ids as `pass` did, and `pass` names an object it
-- made: a loop can use up what its last pass made
-- (docs/decisions/which-loops-a-shortcut-can-repeat.md).
passBefore :: Seq.Seq PlayedDecision.PlayedDecision -> NonEmpty.NonEmpty PlayedDecision.PlayedDecision -> Maybe (NonEmpty.NonEmpty PlayedDecision.PlayedDecision)
passBefore earlier pass = do
  before <- NonEmpty.nonEmpty (Foldable.toList (latestOf (Foldable.length pass) earlier))
  let alike was is =
        PlayedDecision.holder was == PlayedDecision.holder is
          && PlayedDecision.made was == PlayedDecision.made is
      named = foldMap (foldMap (Const.getConst . ObjectIds.response (Const.Const . Set.singleton) . ShortcutAnswer.response) . PlayedDecision.answers) pass
  Monad.guard (Foldable.length before == Foldable.length pass && Foldable.and (NonEmpty.zipWith alike before pass))
  Monad.guard (Foldable.any (Maybe.isJust . placeOf (madeIn before)) named)
  pure before

latestOf :: Int -> Seq.Seq a -> Seq.Seq a
latestOf size decided = Seq.drop (Seq.length decided - size) decided

-- | The objects a run of decisions made: each decision's first id, how many it
-- handed out and how many those before it did. The ids of two decisions need
-- not adjoin, a Grand Melee turn beside them handing out its own between (CR
-- 807.4b).
madeIn :: (Foldable.Foldable t) => t PlayedDecision.PlayedDecision -> Map.Map ObjectId.ObjectId (Word.Word64, Word.Word64)
madeIn =
  let add (before, places) decision = case PlayedDecision.made decision of
        0 -> (before, places)
        count -> (before + count, Map.insert (PlayedDecision.nextObject decision) (count, before) places)
   in snd . Foldable.foldl' add (0, Map.empty)

-- | How many objects a run of decisions made before this one, if it made it.
placeOf :: Map.Map ObjectId.ObjectId (Word.Word64, Word.Word64) -> ObjectId.ObjectId -> Maybe Word.Word64
placeOf places oid = do
  (start, (count, before)) <- Map.lookupLE oid places
  let along = ObjectId.unwrap oid - ObjectId.unwrap start
  Monad.guard (along < count)
  pure (before + along)

-- | The object a run of decisions made at a place (`placeOf`).
objectAt :: Map.Map ObjectId.ObjectId (Word.Word64, Word.Word64) -> Word.Word64 -> Maybe ObjectId.ObjectId
objectAt places place = Maybe.listToMaybe $ do
  (start, (count, before)) <- Map.toList places
  Monad.guard (before <= place && place - before < count)
  pure (offset (place - before) start)

offset :: Word.Word64 -> ObjectId.ObjectId -> ObjectId.ObjectId
offset count = ObjectId.MkObjectId . (+ count) . ObjectId.unwrap

-- | An object an answer of `pass` names, as a repeat begun at a moment names it
-- (CR 400.7): one the pass made, as the one made at the same place in this
-- repeat, ids being handed out in order; one `preceding`, the pass before it,
-- made, as the one made at the same place in the pass before this repeat; any
-- other, as what it has become since.
renamed :: Maybe (NonEmpty.NonEmpty PlayedDecision.PlayedDecision) -> NonEmpty.NonEmpty PlayedDecision.PlayedDecision -> Moment -> ObjectId.ObjectId -> ObjectId.ObjectId
renamed before pass at =
  let own = madeIn pass
      earlier = foldMap madeIn before
      latest = madeIn (latestOf (Foldable.length pass) (LoopTrail.played (trail at)))
      since = loggedSince (PlayedDecision.logged (NonEmpty.head pass)) (game at)
   in \oid -> case (placeOf own oid, placeOf earlier oid) of
        (Just place, _) -> offset place (nextObject (game at))
        (_, Just place) -> Maybe.fromMaybe oid (objectAt latest place)
        _ -> became since oid

-- | The object `oid` became, following each move of it `events` log, as each
-- makes it a new object (CR 400.7).
became :: Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> ObjectId.ObjectId
became events oid =
  let follow current entry = case LoggedEvent.event entry of
        GameEvent.Moved moved | ZoneChange.departed (Moved.change moved) == current -> ZoneChange.object (Moved.change moved)
        _ -> current
   in Foldable.foldl' follow oid events

-- | `pid`'s pass played once more from `now`, with the moment to play the next
-- from; Nothing where it doesn't go as it did: a decision falls to someone
-- else, hands out another number of objects, doesn't take the answers
-- (`answering`), is followed by other steps or can't itself be repeated; or it
-- leaves anyone but `pid` with priority, or the game over.
lap :: Deciding -> PlayerId.PlayerId -> Maybe (NonEmpty.NonEmpty PlayedDecision.PlayedDecision) -> NonEmpty.NonEmpty PlayedDecision.PlayedDecision -> Moment -> Maybe (Lap, Moment)
lap deciding pid before pass now =
  let rename = renamed before pass now
      step at (decision, count) = do
        Monad.guard (TurnRegisters.priority (GameState.turn (game at)) == Just (PlayedDecision.holder decision))
        Monad.guard (nextObject (game at) == offset count (nextObject (game now)))
        (again, here, next) <- turned deciding pid rename (fmap ShortcutAnswer.response (PlayedDecision.answers decision)) at
        Monad.guard (PlayedDecision.entered again == PlayedDecision.entered decision)
        pure (next, here)
      walk at remaining = case remaining of
        [] -> Just ([], at)
        decision : rest -> do
          (next, here) <- step at decision
          (others, final) <- walk next rest
          pure (here : others, final)
   in do
        (walked, final) <- walk now (zip (NonEmpty.toList pass) (List.scanl' (+) 0 (fmap PlayedDecision.made (NonEmpty.toList pass))))
        Monad.guard (TurnRegisters.priority (GameState.turn (game final)) == Just pid)
        Monad.guard (goesOn final)
        reached <- NonEmpty.nonEmpty walked
        let left = kept final
        seq left (pure (MkLap {turnings = reached, end = left}, final))

-- | Whether the game at a moment is neither over nor restarted.
goesOn :: Moment -> Bool
goesOn at = Maybe.isNothing (GameState.result (game at)) && GameState.restartSignal (game at) == RestartSignal.Playing

-- | The decision at a moment, given these answers, their objects `rename`d
-- (`answering`): what it was, played again, and where it leaves the game.
-- Nothing where it can't itself be repeated (`record`). What `pid`, who
-- proposes it, did with priority is not kept, nobody asking it.
turned :: Deciding -> PlayerId.PlayerId -> (ObjectId.ObjectId -> ObjectId.ObjectId) -> [Response.Response] -> Moment -> Maybe (PlayedDecision.PlayedDecision, Turning, Moment)
turned deciding pid rename given at = do
  (next, other) <- answering deciding rename given at
  _ Seq.:|> again <- Just (LoopTrail.played (trail next))
  Monad.guard (Seq.length (LoopTrail.played (trail next)) == Seq.length (LoopTrail.played (trail at)) + 1)
  let here = kept at
  seq here (pure (again, MkTurning {began = here, instead = if PlayedDecision.holder again == pid then Nothing else other, chose = Set.fromList (fmap ShortcutAnswer.player (choicesOf again))}, next))

-- | A moment without what it is handed. Forced where it is used, or it would
-- hold what it lets go.
kept :: Moment -> Moment
kept at = at {handed = Nothing}

-- | The decision at a moment, given these answers, their objects
-- `rename`d: where it leaves the game, and what its player did with priority,
-- where they were offered anything else. Nothing where an answer doesn't fit
-- its prompt or isn't on offer (checked here, since the engine reads an
-- unoffered action as Pass), where a question has none left or an answer no
-- question, or where the window closes. Every seat goes on playing (CR 104.3a).
answering :: Deciding -> (ObjectId.ObjectId -> ObjectId.ObjectId) -> [Response.Response] -> Moment -> Maybe (Moment, Maybe Action.Action)
answering deciding rename given at =
  let go :: [Response.Response] -> Maybe Action.Action -> Program.Program (Asked.Asked GameState.GameState) ((PriorityWindow.PriorityWindow, Handed), GameState.GameState) -> Maybe (Moment, Maybe Action.Action)
      go remaining other program = case program of
        Program.Return ((PriorityWindow.Open left, handing), gs) | Foldable.null remaining -> Just (MkMoment gs left handing, other)
        Program.Return _ -> Nothing
        Program.Then question _ k -> case (Asked.prompt question, remaining) of
          (Prompt.Concede _, _) -> go remaining other (k Concession.Continues)
          (prompt, next : rest) -> do
            answer <- Replay.decode prompt (Identity.runIdentity (ObjectIds.response (Identity.Identity . rename) next))
            Monad.guard (Offered.withinOffer prompt answer)
            go rest (Monad.mplus other (besides prompt answer)) (k answer)
          (_, []) -> Nothing
      besides :: Prompt.Prompt r -> r -> Maybe Action.Action
      besides prompt answer = case prompt of
        Prompt.ChooseAction _ _ menu | Foldable.any (/= answer) menu -> Just answer
        _ -> Nothing
   in go given Nothing (State.runStateT (deciding (handed at) (trail at)) (game at))

-- Passing ---------------------------------------------------------------------

-- | Whether `pid`, with priority, may propose that every player passes up to a
-- later place (CR 733.2a). How far that goes is not worked out here, this
-- being read at every grant: one that goes nowhere is `impassable` once
-- proposed.
--
-- In a Grand Melee (CR 807.4b) the passing is for the stack `now` is at alone
-- (docs/decisions/what-the-other-running-turns-do-during-a-shortcut.md).
passable :: PlayerId.PlayerId -> Moment -> Bool
passable pid now =
  not (LoopTrail.impassable (trail now))
    && LoopTrail.stopping (trail now) /= Just (pid, Action.Pass)
    && mostRepeats (game now) > 0

stackOf :: Moment -> [ObjectId.ObjectId]
stackOf = TurnRegisters.stack . GameState.turn . game

-- | Every player passing from `now`, as passes played once, one to each place
-- it may end, nearest first, with whether the passing has to end there: the
-- stack empty, if anything is on it; each later step a player has priority in,
-- as it begins, the first of each name; and in a later step, where the passing
-- ends.
--
-- That is the last place a player has priority before anything but a pass is
-- asked, a hidden card or a random result is shown or the game ends; the step
-- `now` is in, come round again; or once each player has passed as often as the
-- host lets a pass repeat. With the stack never empty and no later step
-- reached, it is the one place offered
-- (docs/decisions/what-a-proposer-learns-from-where-a-shortcut-ends.md).
passing :: Deciding -> PlayerId.PlayerId -> Moment -> [(Pass, Bool)]
passing deciding pid now =
  let turnOf = TurnRegisters.turnNumber . GameState.turn . game
      home at = stepOf (game at) == stepOf (game now) && turnOf at > turnOf now
      step at = do
        Monad.guard (not (home at))
        (decision, turning, next) <- turned deciding pid id [Response.ChoseAction Action.Pass] at
        Monad.guard (goesOn next && Maybe.isJust (TurnRegisters.priority (GameState.turn (game next))))
        let there = kept next
        seq there (pure ((decision, turning, there), next))
      longest = Natural.toIntSaturating (mostRepeats (game now) * Natural.length (Game.stillPlaying (game now)))
      walked = take longest (List.unfoldr step now)
      left = not . Foldable.null . PlayedDecision.entered
      within = takeWhile (\(decision, _, _) -> not (left decision)) walked
      emptied = List.findIndex (\(_, _, at) -> Foldable.null (stackOf at)) within
      later = ListUtils.nubOrdOn snd (Maybe.mapMaybe (\(i, (decision, _, at)) -> if left decision then Just (i, stepOf (game at)) else Nothing) (zip [0 ..] walked))
      ending (i, reached, short) = do
        taken <- NonEmpty.nonEmpty (take (i + 1) walked)
        let (_, _, final) = NonEmpty.last taken
        pure
          ( MkPass
              { decisions = fmap (\(decision, _, _) -> decision) taken,
                preceding = Nothing,
                upTo = reached,
                laps = NonEmpty.singleton MkLap {turnings = fmap (\(_, turning, _) -> turning) taken, end = final}
              },
            short
          )
      ends = case (stackOf now, emptied) of
        (_ : _, Just i) -> [(i, Nothing, False)]
        (_ : _, Nothing) | Foldable.null later -> [(Foldable.length walked - 1, Nothing, True)]
        _ -> []
      farthest = do
        (decision, _, at) <- Maybe.maybeToList (snd <$> List.unsnoc walked)
        Monad.guard (not (Foldable.null later) && not (left decision))
        pure (Foldable.length walked - 1, Just (stepOf (game at)), True)
   in Maybe.mapMaybe ending (ends <> fmap (\(i, reached) -> (i, Just reached, False)) later <> farthest)

-- Proposing -------------------------------------------------------------------

-- | CR 733.2a: ask `pid` which of these passes to repeat from `now` and how
-- many times, again with the count it can do where that is fewer; then have
-- each other player review it (`reviewed`). Taken back, or answered with none
-- of these, it leaves the game as it was, `pid` to be asked for an action
-- again.
propose :: PlayerId.PlayerId -> NonEmpty.NonEmpty Pass -> Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
propose pid offered now =
  let gs = game now
      asking limits = do
        answer <- Game.choose (Prompt.ProposeShortcut (Decide.deciderFor pid gs) pid (fmap (\(pass, most) -> shortcutPass now pass most (most < mostRepeats gs)) limits))
        case answer of
          Just (ShortcutRepeat.MkShortcutRepeat which times)
            | Just (pass, most) <- lookup which (zip [0 ..] (NonEmpty.toList limits)),
              1 <= times,
              times <= most -> do
                let agreed = NonEmpty.take (Natural.toIntSaturating times) (laps pass)
                    -- Who could act where is asked of each repeat as it is
                    -- counted, the menu that answers it holding a snapshot.
                    able = Foldable.foldl' (\n repeated -> Foldable.foldr (seq . instead) (n + 1) (turnings repeated)) 0 agreed
                if able < times
                  then asking (NonEmpty.zipWith (\i (other, limit) -> (other, if i == which then able else limit)) (NonEmpty.iterate (+ 1) 0) limits)
                  else reviewed pid pass agreed now
          _ -> adopt now
   in asking (fmap (\pass -> (pass, mostRepeats gs)) offered)

-- | CR 733.2a: ask `pid` to which of these places to propose that every
-- player passes from `now` (`passing`), telling them where that leads and, with
-- no reason given, whether it can go no further
-- (docs/decisions/what-a-proposer-learns-from-where-a-shortcut-ends.md); then
-- have each other player review it. Taken back, or where it goes nowhere, `pid`
-- is asked for an action again.
proposePassing :: Deciding -> PlayerId.PlayerId -> Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
proposePassing deciding pid now = case NonEmpty.nonEmpty (passing deciding pid now) of
  Nothing -> adopt now {trail = (trail now) {LoopTrail.impassable = True}}
  Just offered -> do
    let gs = game now
    answer <- Game.choose (Prompt.ProposeShortcut (Decide.deciderFor pid gs) pid (fmap (\(pass, short) -> shortcutPass now pass 1 short) offered))
    case answer of
      Just (ShortcutRepeat.MkShortcutRepeat which 1) | Just (pass, _) <- lookup which (zip [0 ..] (NonEmpty.toList offered)) -> reviewed pid pass (NonEmpty.toList (laps pass)) now
      _ -> adopt now

-- | A pass as its proposer is offered it, up to this many times.
shortcutPass :: Moment -> Pass -> Natural.Type.Natural -> Bool -> ShortcutPass.ShortcutPass
shortcutPass now pass most short =
  ShortcutPass.MkShortcutPass
    { ShortcutPass.steps = stepsOf now pass,
      ShortcutPass.upTo = upTo pass,
      ShortcutPass.most = most,
      ShortcutPass.exhausted = short
    }

-- | A pass as a player is shown it: each object as it is now, or as the pass
-- named it where it has left the game since; one the pass before made, as the
-- one the first repeat names.
stepsOf :: Moment -> Pass -> NonEmpty.NonEmpty ShortcutStep.ShortcutStep
stepsOf now pass =
  let gs = game now
      since = loggedSince (PlayedDecision.logged (NonEmpty.head (decisions pass))) gs
      again = renamed (preceding pass) (decisions pass) now
      earlier = foldMap madeIn (preceding pass)
      current oid
        | Maybe.isJust (placeOf earlier oid) = again oid
        | otherwise = let later = became since oid in if Maybe.isJust (Game.lookupObject later gs) then later else oid
      topped top = case top of
        StackTop.Spell oid -> StackTop.Spell (current oid)
        StackTop.Ability source -> StackTop.Ability (fmap current source)
      shown decision =
        ShortcutStep.MkShortcutStep
          { ShortcutStep.player = PlayedDecision.holder decision,
            ShortcutStep.action = Identity.runIdentity (ObjectIds.action (Identity.Identity . current) (PlayedDecision.action decision)),
            ShortcutStep.during = PlayedDecision.during decision,
            ShortcutStep.top = fmap topped (PlayedDecision.top decision),
            ShortcutStep.choices =
              fmap
                ( \given ->
                    given
                      { ShortcutAnswer.response = Identity.runIdentity (ObjectIds.response (Identity.Identity . current) (ShortcutAnswer.response given)),
                        ShortcutAnswer.pick = fmap (Identity.runIdentity . ObjectIds.pick (Identity.Identity . current)) (ShortcutAnswer.pick given)
                      }
                )
                (choicesOf decision)
          }
   in fmap shown (decisions pass)

-- | CR 733.2b: each other player still in the game, in turn order from `pid`,
-- accepts what `pid` proposed, or stops it at a decision where they could do
-- otherwise with priority, or that has them choose something later, whoever
-- has priority in it; each sees it as already shortened
-- (docs/decisions/where-a-player-may-stop-a-shortcut.md). Then the game is
-- where that leaves it, the player who shortened it not to do there what it
-- proposed, where that was all they chose (CR 733.2c).
reviewed :: PlayerId.PlayerId -> Pass -> [Lap] -> Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
reviewed pid pass agreed now =
  let gs = game now
      others = filter (\other -> other /= pid && Foldable.elem other (Game.stillPlaying gs)) (Game.turnOrderFrom pid gs)
      reached = do
        (n, repeated) <- zip [1 ..] agreed
        (i, turning) <- zip [0 ..] (NonEmpty.toList (turnings repeated))
        pure (ShortcutPoint.MkShortcutPoint n i, turning)
      -- What `other` did with priority in a decision, if they could have done
      -- anything else.
      acted other turning = Monad.guard (TurnRegisters.priority (GameState.turn (game (began turning))) == Just other) *> instead turning
      review stopped other = do
        let sooner point = Foldable.all ((point <) . snd) stopped
            points = do
              (point, turning) <- takeWhile (sooner . fst) reached
              Monad.guard (Set.member other (chose turning) || Maybe.isJust (acted other turning))
              pure point
            proposal =
              ShortcutProposal.MkShortcutProposal
                { ShortcutProposal.proposer = pid,
                  ShortcutProposal.steps = stepsOf now pass,
                  ShortcutProposal.upTo = upTo pass,
                  ShortcutProposal.times = Natural.length agreed,
                  ShortcutProposal.stopped = stopped
                }
        answer <- Game.choose (Prompt.ReviewShortcut (Decide.deciderFor other gs) other proposal points)
        pure $ case answer of
          Just point | Foldable.elem point points -> Just (other, point)
          _ -> stopped
   in do
        stopped <- Foldable.foldlM review Nothing others
        adopt . Maybe.fromMaybe now $ case stopped of
          Nothing -> fmap (end . snd) (List.unsnoc agreed)
          Just (other, point) -> do
            turning <- lookup point reached
            let at = began turning
                barred = Monad.guard (Set.notMember other (chose turning)) *> acted other turning
            pure at {trail = (trail at) {LoopTrail.stopping = fmap ((,) other) barred}}

adopt :: Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
adopt moment = (PriorityWindow.Open (trail moment), handed moment) <$ State.put (game moment)
