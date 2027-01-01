{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search.Rollout, Parun.Play.Search.Evaluation,
-- Parun.Engine.Engine.resumePriority and
-- Parun.Engine.Engine.resumeTurnBasedAction: a restarted priority decision or
-- combat declaration, and playouts of one decision.
module Parun.SearchRolloutSpec where

import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Parun.BotSpec as BotSpec
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Evaluation as Evaluation
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Features as Features
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Weights as Weights

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  let viewer = S.alice
   in Spec.describe s "Search" $ do
        Spec.it s "a restarted priority decision asks its holder again, in the same step, offering the same menu" $ do
          (gs, menu) <- decision s registry
          Spec.assertEqWith s "the step and the menu asked again" (asksAgain (State.runStateT Engine.resumePriority gs)) (Just (TurnRegisters.phase (GameState.turn gs), menu))

        Spec.it s "two playouts of one decision share no state" $ do
          (gs, menu) <- decision s registry
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 400, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              playout option n = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Rollout.rollout (S.fixtureRegistry []) budget Weights.neutral (pure ()) Engine.resumePriority viewer [Rollout.acting viewer option] gs) (S.seeded n))
          case Choices.options Visibility.Visible viewer gs menu of
            one : two : _ -> do
              first <- playout one 3
              _ <- playout two 3
              again <- playout one 3
              Spec.assertEqWith s "the first option's playout again" again first
            _ -> Spec.assertFailure s "a decision offers two options"

        Spec.it s "a playout is cut off once it begins the turn after its decision's, short of a result" $ do
          (gs, menu) <- decision s registry
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 0, SearchBudget.prompts = 100000, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
          scores <- traverse (\(option, n) -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Rollout.rollout (S.fixtureRegistry []) budget Weights.neutral (pure ()) Engine.resumePriority viewer [Rollout.acting viewer option] gs) (S.seeded n))) (zip (Choices.options Visibility.Visible viewer gs menu) [1 ..])
          Spec.assertBool s (Foldable.all (\score -> abs score < Evaluation.won) scores) ("every playout scored short of a result: " <> show scores)

        Spec.it s "a cut-off playout scores its position by the weights, each side's features weighted" $ do
          (gs, attacker) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareAttackers decider pid candidates | Choices.searchable asked decider pid (Choices.attacks candidates) -> Just (Asked.game asked, pid)
            _ -> Nothing
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 0, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              only side feature = Weights.MkWeights {Weights.ours = if side then feature else zero, Weights.theirs = if side then zero else feature}
              scored weights = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Rollout.rollout (S.fixtureRegistry []) budget weights (pure ()) Engine.resumeTurnBasedAction attacker [Rollout.attacking attacker []] gs) (S.seeded 1))
              controlled pid = filter (\oid -> Projection.View.controllerOf oid gs == Just pid) (Set.toList (GameState.battlefield gs))
              creatures pid = filter (\oid -> Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (controlled pid)
              counts pid =
                [ ("life", zero {Features.life = 1}, maybe 0 Player.life (Map.lookup pid (GameState.players gs))),
                  ("hand", zero {Features.hand = 1}, toInteger (Foldable.length (handOf gs pid))),
                  ("power", zero {Features.power = 1}, Foldable.sum (fmap (\oid -> max 0 (Maybe.fromMaybe 0 (Projection.powerOf oid gs))) (creatures pid))),
                  ("toughness", zero {Features.toughness = 1}, Foldable.sum (fmap (\oid -> max 0 (Maybe.fromMaybe 0 (Projection.toughnessOf oid gs))) (creatures pid))),
                  ("lands", zero {Features.lands = 1}, toInteger (Foldable.length (filter (\oid -> Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (controlled pid)))),
                  ("permanents", zero {Features.permanents = 1}, toInteger (Foldable.length (controlled pid))),
                  ("mana sources", zero {Features.manaSources = 1}, 0)
                ]
          Spec.assertBool s (not (Foldable.null (creatures attacker))) "the attacker controls a creature"
          Foldable.for_ (counts attacker) $ \(name, feature, count) -> do
            got <- scored (only True feature)
            Spec.assertEqWith s ("our " <> name) got count
          Foldable.for_ (foldMap counts (filter (/= attacker) (Map.keys (GameState.players gs)))) $ \(name, feature, count) -> do
            got <- scored (only False feature)
            Spec.assertEqWith s ("their " <> name) got (negate count)

        Spec.it s "CR 605.1 a player's mana sources are the nonland permanents that make them more mana than they cost, turn after turn" $ do
          let counted mine hers = do
                built <- S.buildBoardOrFail s registry (S.board (S.battlefield S.alice mine :| [S.battlefield S.bob hers]) S.alice Phase.PostcombatMain)
                let gs = Staged.state built
                pure (fmap Features.manaSources (Map.elems (Evaluation.featuresOfAll gs)))
              growth host = (S.cardSetup "Wild Growth") {Placement.attached = Just (Label.MkLabel (Text.pack host))}
              forests = ([S.settled "mine" "Forest"], [S.settled "hers" "Forest"])
          taps <- traverse (\name -> counted [S.cardSetup name] []) ["Talisman of Hierarchy", "Azorius Signet", "Llanowar Elves"]
          Spec.assertEqWith s "a Talisman, a Signet and an Elf" taps ([1, 0] <$ taps)
          tapped <- counted [(S.cardSetup "Talisman of Hierarchy") {Placement.tapped = TapState.Tapped}] []
          Spec.assertEqWith s "a tapped Talisman" tapped [1, 0]
          others <- traverse (\name -> counted [S.cardSetup name] []) ["Forest", "City of Brass", "Lotus Petal", "Mana Cylix", "Everflowing Chalice", "Grizzly Bears"]
          Spec.assertEqWith s "two lands, one spent for its mana, one adding what it costs, one adding none and a Bears" others ([0, 0] <$ others)
          growing <- counted (growth "mine" : fst forests) (snd forests)
          Spec.assertEqWith s "Wild Growth on its controller's Forest" growing [1, 0]
          given <- counted (growth "hers" : fst forests) (snd forests)
          Spec.assertEqWith s "Wild Growth on the opponent's Forest" given [0, 1]

        Spec.it s "cut-off playouts evaluated past a win's score are ranked by their positions, each short of a win" $ do
          (gs, attacker) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareAttackers decider pid candidates | Choices.searchable asked decider pid (Choices.attacks candidates) -> Just (Asked.game asked, pid)
            _ -> Nothing
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 0, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              living weight = Weights.MkWeights {Weights.ours = zero {Features.life = weight}, Weights.theirs = zero}
              atLife n = gs {GameState.players = Map.adjust (\p -> p {Player.life = n}) attacker (GameState.players gs)}
              scored weights world = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Rollout.rollout (S.fixtureRegistry []) budget weights (pure ()) Engine.resumeTurnBasedAction attacker [Rollout.attacking attacker []] world) (S.seeded 1))
          lower <- scored (living 100) (atLife 20)
          higher <- scored (living 100) (atLife 30)
          Spec.assertEqWith s "life 20 at 100 a point, 1000 tanh 2" lower 964
          Spec.assertEqWith s "life 30 at 100 a point, 1000 tanh 3" higher 995
          vast <- scored (living 1000000) (atLife 20)
          Spec.assertEqWith s "a position a million times a win's score, still short of one" vast (Evaluation.won - 1)
          deficit <- scored (living (-1000000)) (atLife 20)
          Spec.assertEqWith s "a position a million times a loss's score, still short of one" deficit (1 - Evaluation.won)

        Spec.it s "CR 508.1 a restarted declaration of attackers asks its declarer again, offering the same creatures" $ do
          (gs, offered) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareAttackers decider pid candidates | Choices.searchable asked decider pid (Choices.attacks candidates) -> Just (Asked.game asked, (pid, candidates))
            _ -> Nothing
          Spec.assertEqWith s "the declarer and the creatures asked again" (declaresAgain (State.runStateT Engine.resumeTurnBasedAction gs)) (Just (Left offered))

        Spec.it s "CR 509.1 a restarted declaration of blockers asks its declarer again, offering the same creatures" $ do
          (gs, offered) <- capturing s registry 3 "a declaration of blockers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareBlockers decider pid blockers attackers | Choices.firstBlocks pid (Asked.game asked) && Choices.searchable asked decider pid (Choices.blocks blockers) -> Just (Asked.game asked, (pid, blockers, attackers))
            _ -> Nothing
          Spec.assertEqWith s "the declarer and the creatures asked again" (declaresAgain (State.runStateT Engine.resumeTurnBasedAction gs)) (Just (Right offered))

        Spec.it s "CR 805.10b / 805.10d a searched declaration answers the part its declarer decides, not a part handed to another player" $ do
          let (mine, handed, attacker) = (ObjectId.MkObjectId 1, ObjectId.MkObjectId 2, ObjectId.MkObjectId 3)
              blocked = Map.singleton mine (Set.singleton attacker)
              fits :: Rollout.Pick -> Prompt.Prompt r -> Bool
              fits (Rollout.MkPick pick) prompt = case pick prompt of
                Rollout.Fits _ -> True
                _ -> False
          Spec.assertBool s (not (fits (Rollout.blocking S.dave blocked) (Prompt.DeclareBlockers (Decider.MkDecider S.bob) S.dave [(handed, [attacker])] [attacker]))) "the part bob decides waits"
          Spec.assertBool s (fits (Rollout.blocking S.dave blocked) (Prompt.DeclareBlockers (Decider.MkDecider S.dave) S.dave [(mine, [attacker])] [attacker])) "dave's own part fits"
          Spec.assertBool s (not (fits (Rollout.attacking S.dave [mine]) (Prompt.DeclareAttackers (Decider.MkDecider S.bob) S.dave [handed]))) "the attack part bob decides waits"
          Spec.assertBool s (fits (Rollout.attacking S.dave [mine]) (Prompt.DeclareAttackers (Decider.MkDecider S.dave) S.dave [mine])) "dave's own attack part fits"

-- Seat 1's first priority decision with a choice from turn 3 on, in a seeded
-- game of the bears decks, the random bot in both seats: the game as asked
-- and the menu offered.
decision :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, [Action.Action])
decision s registry = capturing s registry 5 "a decision" $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction decider pid menu
    | pid == S.alice && Choices.searchable asked decider pid (Choices.options Visibility.Visible pid (Asked.game asked) menu) -> Just (Asked.game asked, menu)
  _ -> Nothing

-- The first prompt from turn 3 on that `found` takes, in a game of the bears
-- decks from `seed`, the random bot in both seats answering everything else.
capturing :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Word.Word32 -> String -> (forall r. Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, x)) -> m (GameState.GameState, x)
capturing s registry seed what found = do
  decks <- fmap snd <$> BotSpec.bears s registry
  capturingIn s decks seed what found

-- 'capturing' in a game of these decks.
capturingIn :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> NonEmpty.NonEmpty Deck.Deck -> Word.Word32 -> String -> (forall r. Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, x)) -> m (GameState.GameState, x)
capturingIn s decks seed what found =
  let lifted :: Registry.Registry (State.StateT (Maybe (GameState.GameState, x)) m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      capture :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT (Maybe (GameState.GameState, x)) m))
      capture = Answerer.MkAnswerer $ \asked -> case found asked of
        Just taken
          | TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) >= 3 -> do
              Game.underneath (State.put (Just taken))
              Game.stop (Text.pack "found")
        _ -> Answerer.unwrap (Game.bot lifted) asked
   in do
        (_, taken) <- State.runStateT (Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (S.seeded seed) Map.empty Nothing (Command.seated 1 decks)) Nothing
        maybe (Spec.assertFailure s ("no " <> what <> " from turn 3 on")) pure taken

-- No feature weighted.
zero :: Features.Features
zero = Features.MkFeatures 0 0 0 0 0 0 0

-- The declarer and the creatures of the first combat declaration a program
-- asks; Nothing if it asks anything else first.
declaresAgain :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Either (PlayerId.PlayerId, [ObjectId.ObjectId]) (PlayerId.PlayerId, [(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId]))
declaresAgain program = case program of
  Program.Then asked _ _ -> case Asked.prompt asked of
    Prompt.DeclareAttackers _ pid candidates -> Just (Left (pid, candidates))
    Prompt.DeclareBlockers _ pid blockers attackers -> Just (Right (pid, blockers, attackers))
    _ -> Nothing
  Program.Return _ -> Nothing

-- The step and the menu of the first priority decision a program asks of seat
-- 1, once it has not conceded; Nothing if it asks anything else first.
asksAgain :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Phase.Phase, [Action.Action])
asksAgain program = case program of
  Program.Then asked _ k -> case Asked.prompt asked of
    Prompt.Concede _ -> asksAgain (k Concession.Continues)
    Prompt.ChooseAction _ pid menu | pid == S.alice -> Just (TurnRegisters.phase (GameState.turn (Asked.game asked)), menu)
    _ -> Nothing
  Program.Return _ -> Nothing

-- The cards behind objects.
sources :: GameState.GameState -> [ObjectId.ObjectId] -> [Source.Source]
sources gs = foldMap (foldMap (pure . Object.source) . (\x -> Engine.Game.lookupObject x gs))

-- A player's hand, the card behind each object in order.
handOf :: GameState.GameState -> PlayerId.PlayerId -> [Source.Source]
handOf gs pid = sources gs (Foldable.toList (Map.findWithDefault mempty pid (GameState.hand gs)))
