{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | The search bot: Monte Carlo search over a seat's priority and combat
-- decisions, flat or by an information-set tree, in worlds dealt
-- consistently with what the seat has seen, the budget's playout policy in
-- every seat.
module Parun.Play.Search where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.Shortcut as Shortcut
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Mulligan as Mulligan
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Payment as Payment
import qualified Parun.Play.Search.Policy as Policy
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Search.Tree as Tree
import qualified Parun.Registry as Registry
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.Zone as Zone

-- | The search bot for its seat: each decision offering a choice
-- ('Choices.searchable') searched by the budget's 'SearchBudget.method' over
-- worlds dealt by 'worlds'; its mulligans by 'Mulligan.policy'; every other
-- prompt as the budget's playouts answer it ('Policy.policyOf').
--
-- A priority decision searches each action beside each 'Step.Line' of the
-- announcements it leads to; the line taken is kept in `aim` and answers those
-- prompts where it still may ('Rollout.stepping'), a prompt it has no answer
-- for searched where there are up to 'Choices.broadest'. Where some action
-- 'Choices.exposes' a creature, every action is played out 'Choices.farther'.
--
-- Past its own mana sources and pool, and what a rule of thumb reads
-- (Parun.Play.Tactics), it reads the whole game only through 'Sample.sample',
-- which deals every card its seat cannot see and does not remember
-- (`recalled`) and every secret choice it was not told, and the opponents' plays (`watched`) only through
-- 'plausibility'. Each prompt a playout answers waits on `breathe` first,
-- letting the caller's other work run, and each searched decision stops once
-- `clock` runs out.
search :: forall m. (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Sample.Prior -> Game.Play m [Watched] -> Game.Play m Sample.Memory -> Aim.Aim m -> Game.Play m () -> Contest.Clock m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
search registry budget weights prior watched recalled aim breathe clock = Answerer.MkAnswerer $ \asked ->
  let dealing pid gs = do
        plays <- watched
        memory <- recalled
        worlds budget prior memory plays pid gs
      best :: SearchBudget.SearchBudget -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> GameState.GameState -> Game.Play m GameState.GameState -> NonEmpty.NonEmpty a -> (a -> Rollout.Move) -> Game.Play m a
      best spent restart pid gs deal choices move = do
        expired <- clock
        case SearchBudget.method spent of
          SearchMethod.Flat -> flat registry spent weights breathe expired restart pid deal choices move
          SearchMethod.InformationSet -> Tree.informationSet registry spent weights breathe expired restart pid gs deal choices move
      unsearched :: Asked.Asked GameState.GameState x -> Game.Play m x
      unsearched = Answerer.unwrap (Policy.policyOf registry budget)
      aimAt x = Aim.held aim >>= \now -> Aim.hold aim now {Aim.aiming = x}
      unaimed = aimAt Nothing >> unsearched asked
      kept decider pid (Aim.MkLined _ fits) = do
        now <- Aim.held aim
        case Aim.aiming now of
          Nothing -> unsearched asked
          Just at -> case Aim.firstFitting fits (Aim.stepsAhead at) of
            Just (step, answer, rest) -> answer <$ aimAt (Just at {Aim.stepsAnswered = Aim.stepsAnswered at <> [step], Aim.stepsAhead = rest})
            Nothing -> do
              deal <- dealing pid (Aim.decisionGame at)
              probe <- deal
              let onwards = do
                    line@(step :| _) <- Aim.onward pid at probe
                    Just answer <- [fits step]
                    pure (step, answer, line)
                  taking (step, answer, line) = answer <$ aimAt (Just at {Aim.stepsAnswered = Aim.stepsAnswered at <> [step], Aim.stepsAhead = NonEmpty.tail line})
              case onwards of
                [only] -> taking only
                first : second : rest
                  | Foldable.null (drop (Choices.broadest - 2) rest) && Choices.restartable asked decider pid -> do
                      chosen <- best budget Engine.resumePriority pid (Aim.decisionGame at) deal (first :| second : rest) (\(_, _, line) -> Rollout.Aimed (Aim.decisionAction at) (NonEmpty.prependList (Aim.stepsAnswered at) line))
                      taking chosen
                _ -> unaimed
   in case Asked.prompt asked of
        Prompt.ChooseAction decider pid menu -> do
          memory <- recalled
          let offered = Choices.options (Sample.topSeen memory pid (Asked.game asked)) pid (Asked.game asked) menu
          case NonEmpty.nonEmpty offered of
            Just actions | Choices.searchable asked decider pid offered -> do
              deal <- dealing pid (Asked.game asked)
              probe <- deal
              (action, line) <- best (if Foldable.any (Choices.exposes pid (Asked.game asked)) actions then Choices.farther budget else budget) Engine.resumePriority pid (Asked.game asked) deal (Maybe.fromMaybe (fmap (\action -> (action, Nothing)) actions) (NonEmpty.nonEmpty (Foldable.concatMap (Aim.aimed pid probe) actions))) (\(a, l) -> maybe (Rollout.Acted a) (Rollout.Aimed a) l)
              action <$ Aim.hold aim Aim.nothingKept {Aim.aiming = Just (Aim.MkAiming (Asked.game asked) action [] (foldMap NonEmpty.toList line))}
            _ -> Aim.hold aim Aim.nothingKept >> unsearched asked {Asked.prompt = Prompt.ChooseAction decider pid offered}
        prompt | Just (decider, pid, how) <- Aim.lined prompt, Decider.unwrap decider == pid -> kept decider pid how
        Prompt.DeclareAttackers decider pid offered
          | Choices.searchable asked decider pid (Choices.attacks offered),
            Just choices <- NonEmpty.nonEmpty (Choices.attackChoices pid offered (Asked.game asked)) -> do
              deal <- dealing pid (Asked.game asked)
              aimAt Nothing
              best budget Engine.resumeTurnBasedAction pid (Asked.game asked) deal choices Rollout.Attacked
        Prompt.DeclareBlockers decider pid candidates _
          | Choices.firstBlocks pid (Asked.game asked) && Choices.searchable asked decider pid (Choices.blocks candidates),
            Just choices <- NonEmpty.nonEmpty (Choices.blockChoices pid candidates (Asked.game asked)) -> do
              deal <- dealing pid (Asked.game asked)
              probe <- deal
              aimAt Nothing
              best budget Engine.resumeTurnBasedAction pid (Asked.game asked) deal (Maybe.fromMaybe choices (NonEmpty.nonEmpty (Choices.thrifty pid probe (NonEmpty.toList choices)))) Rollout.Blocked
        prompt
          | Just _ <- Payment.paymentPayer prompt -> do
              owed <- fmap (Payment.debtsAt prompt (Asked.game asked) . Aim.debts) (Aim.held aim)
              answer <- maybe unaimed pure (Payment.paymentAnswer owed prompt (Asked.game asked))
              now <- Aim.held aim
              answer <$ Aim.hold aim now {Aim.debts = Payment.answeredTo prompt answer (Asked.game asked) owed}
        Prompt.DeclareMulligan decider pid _
          | Decider.unwrap decider == pid -> fst (Mulligan.policy (Asked.game asked) 0 (Engine.Game.zoneMembers Zone.Hand pid (Asked.game asked))) <$ aimAt Nothing
        Prompt.Bottom decider pid cards count
          | Decider.unwrap decider == pid -> snd (Mulligan.policy (Asked.game asked) count cards) <$ aimAt Nothing
        Prompt.Concede _ -> unsearched asked
        _ -> unaimed

-- | Flat Monte Carlo: each of `pid`'s choices played out ('Rollout.rollout') in
-- `SearchBudget.samples` worlds `deal` deals, every option in each world from
-- the same random stream, until `expired` ('Contest.spending'); the one taken by
-- 'Contest.contested'.
flat :: (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Play m Bool -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> Game.Play m GameState.GameState -> NonEmpty.NonEmpty a -> (a -> Rollout.Move) -> Game.Play m a
flat registry budget weights breathe expired restart pid deal choices move = do
  let play world tallies (index, option) = do
        scored <- Rollout.rollout registry budget weights breathe restart pid (Rollout.picking pid (move option)) world
        pure (Map.insertWith (flip (<>)) index (Seq.singleton scored) tallies)
  Contest.contested budget expired deal play id Map.empty choices move

-- | A priority decision a player made (CR 117.1): the player, the game as
-- they were asked and the action they took.
type Watched = (PlayerId.PlayerId, GameState.GameState, Action.Action)

-- | Keeps each 'Choices.restartable' priority decision a player makes, however
-- many options its player saw, its action one of the 'Choices.options'
-- searched, through `keep`, which is given the decisions kept before and
-- returns them less every one 'stale' now, the new one after them, its spine
-- forced once the result is, so no stale game is held. A declaration of
-- attackers or blockers is not kept: the battlefield decides it (CR 508.1a,
-- 509.1a), which every world deals alike.
watching :: (Monad m) => (([Watched] -> [Watched]) -> m ()) -> Observer.Observer (Game.Play m)
watching keep =
  Observer.MkObserver
    { Observer.before = const (pure ()),
      Observer.after = \asked answer -> case Asked.prompt asked of
        Prompt.ChooseAction decider pid _
          | not (Foldable.null (Choices.options Visibility.Visible pid (Asked.game asked) [answer])) && Choices.restartable asked decider pid ->
              Game.underneath (keep (\plays -> let kept = filter (not . stale (Asked.game asked)) plays <> [(pid, Asked.game asked, answer)] in seq (Foldable.length kept) kept))
        _ -> pure ()
    }

-- | Whether a play is no longer weighed in `gs`: made before the turn
-- before `gs`'s, which keeps the weighing to a reduced budget, or none of the
-- cards in its player's hand then is there now, so it says nothing of it.
stale :: GameState.GameState -> Watched -> Bool
stale gs (pid, past, _) =
  let handIn g = Map.findWithDefault mempty pid (GameState.hand g)
      turnOf g = TurnRegisters.turnNumber (GameState.turn g)
   in turnOf past + 1 < turnOf gs || not (Foldable.any (\x -> Foldable.elem x (handIn gs)) (handIn past))

-- | How `viewer`, remembering `memory`, deals each playout's world from `gs`:
-- with no `SearchBudget.candidates`, a fresh 'Sample.sample' each; otherwise
-- that many samples drawn once, then each playout's drawn among them weighted
-- by its 'plausibility' given the opponents' `plays`, evenly when every weight
-- is 0.
worlds :: (Monad m) => SearchBudget.SearchBudget -> Sample.Prior -> Sample.Memory -> [Watched] -> PlayerId.PlayerId -> GameState.GameState -> Game.Play m (Game.Play m GameState.GameState)
worlds budget prior memory plays viewer gs
  | SearchBudget.candidates budget == 0 = pure (Sample.sample prior memory viewer gs)
  | otherwise = do
      drawn <- Monad.replicateM (Natural.toIntSaturating (SearchBudget.candidates budget)) (Sample.sample prior memory viewer gs)
      weighed <- traverse (\world -> fmap (\w -> (w, world)) (plausibility prior memory viewer plays gs world)) drawn
      pure $ case NonEmpty.nonEmpty weighed of
        Nothing -> Sample.sample prior memory viewer gs
        Just pool
          | Foldable.all ((== 0) . fst) pool -> Generator.pick (fmap snd pool)
          | otherwise -> Generator.weighted pool

-- | How likely the opponents of `viewer`, remembering `memory`, were to make
-- their `plays` not 'stale' had `gs`'s unseen cards been `world`'s, each play
-- scored as the random bot choosing among the options searched
-- ('Choices.options'), the opponent model: one over their number in the game as
-- it was, 0 if its action is not among them, its cards `viewer` could not see
-- then dealt anew ('Sample.sample') save those it still cannot see now, which
-- hold `world`'s, and those its action names, which hold what each 'became' in
-- `world`. A play none of whose then-unseen cards in its player's hand is still
-- unseen counts 1, as does one whose restarted menu is not asked first
-- (Engine.resumePriority).
plausibility :: (Monad m) => Sample.Prior -> Sample.Memory -> PlayerId.PlayerId -> [Watched] -> GameState.GameState -> GameState.GameState -> Game.Play m Rational
plausibility prior memory viewer plays gs world =
  fmap Foldable.product
    . Traversable.for
      ( do
          play@(pid, _, _) <- plays
          Monad.guard (pid /= viewer)
          Monad.guard (not (stale gs play))
          pure play
      )
    $ \(pid, past, action) -> do
      let hiddenNow = Set.fromList (Sample.unseen memory viewer gs pid)
          hiddenThen = Sample.unseen memory viewer past pid
          shared = filter (\x -> Set.member x hiddenNow) hiddenThen
          named = filter (\x -> Foldable.elem x hiddenThen) (fst (ObjectIds.action (\oid -> ([oid], oid)) action))
          heldThen = Map.findWithDefault mempty pid (GameState.hand past)
      if not (Foldable.any (\x -> Foldable.elem x heldThen) shared)
        then pure 1
        else do
          redealt <- Sample.sample prior memory viewer past
          let carried = Foldable.foldl' (carry world) redealt (fmap (\oid -> (oid, oid)) shared <> fmap (\oid -> (became past gs oid, oid)) named)
          pure $ case menuAgain pid carried of
            Just menu | n <- Foldable.length (Choices.options Visibility.Visible pid carried menu), n > 0 -> if Foldable.elem action menu then 1 / toRational n else 0
            _ -> 1

-- | The object `oid` of `past` became in `gs`, following each move of it
-- logged since ('Sample.logOf').
became :: GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId
became past gs = Shortcut.became (Seq.drop (Seq.length (Sample.logOf past)) (Sample.logOf gs))

-- | `target` with its object `into` holding what object `from` holds in
-- `holder`, its printing interned in `target`.
carry :: GameState.GameState -> GameState.GameState -> (ObjectId.ObjectId, ObjectId.ObjectId) -> GameState.GameState
carry holder target (from, into) = case Engine.Game.lookupObject from holder of
  Nothing -> target
  Just object ->
    let (source, interned) = case Object.source object of
          Source.OfCard pid | Just printing <- Engine.Game.printingOf pid holder -> let (pid', g) = Engine.Game.intern printing target in (Source.OfCard pid', g)
          other -> (other, target)
     in interned {GameState.objects = Map.adjust (\o -> o {Object.source = source, Object.identity = Object.identity object}) into (GameState.objects interned)}

-- | The menu of `pid`'s priority decision restarted in `gs`
-- (Engine.resumePriority), every concession prompt before it answered
-- Continues; Nothing if anything else is asked first or play ends.
menuAgain :: PlayerId.PlayerId -> GameState.GameState -> Maybe [Action.Action]
menuAgain pid gs =
  let go :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe [Action.Action]
      go program = case program of
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.Concede _ -> go (k Concession.Continues)
          Prompt.ChooseAction _ holder menu | holder == pid -> Just menu
          _ -> Nothing
        Program.Return _ -> Nothing
   in go (State.runStateT Engine.resumePriority gs)
