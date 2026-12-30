{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search and Parun.Play.Search.Tree: what the search bot
-- attacks with, how long it takes, and what the tree sees that the flat search
-- does not.
module Parun.SearchSpec where

import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.BotSpec as BotSpec
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Features as Features
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.Zone as Zone

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Search" $ do
    Spec.it s "the search bot attacks an opponent at 1 life who has nothing untapped" $ do
      (_, asked) <- openAttack s registry
      declared <- traverse (searched s asked) [1 .. 4]
      Spec.assertBool s (not (Foldable.any Foldable.null declared)) "attacked in every seed"

    Spec.it s "the search bot at 3 life keeps its only creature home before a tapped Hill Giant that would kill it on the swing back" $ do
      asked <- swingBack s registry
      declared <- traverse (searchedAt s (fst PlayOptions.bot) Weights.neutral asked) [1 .. 8]
      Spec.assertEqWith s "no attack in any seed" declared ([] <$ declared)

    Spec.it s "the search bot waits on its breathe at the prompts its playouts answer, flat or by an information-set tree" $ do
      (_, asked) <- openAttack s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          breaths method = State.execStateT (Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (Registry.hoist Trans.lift (S.fixtureRegistry [])) (budget method) Weights.neutral Sample.known (pure []) (pure Sample.blank) Aim.unkept (Game.underneath (State.modify' (+ 1))) Contest.unhurried) asked) (S.seeded 1))) (0 :: Natural.Type.Natural)
      flatly <- breaths SearchMethod.Flat
      treed <- breaths SearchMethod.InformationSet
      -- Two samples of at least two choices: more breaths than playouts.
      Spec.assertBool s (flatly > 4 && treed > 4) ("breathed " <> show (flatly, treed))

    Spec.it s "the search bot whose clock runs out stops playing out there, taking the best option played out so far against an opponent at 1 life who has nothing untapped, flat or by an information-set tree" $ do
      (_, asked) <- openAttack s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 4, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          -- A clock counting the times it is asked, out from the `after`th.
          counting after = pure (Game.underneath (State.state (\asks -> (asks >= after, asks + 1))))
          timed method after seed = State.runStateT (Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (Registry.hoist Trans.lift (S.fixtureRegistry [])) (budget method) Weights.neutral Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) (counting after)) asked) (S.seeded seed))) (0 :: Natural.Type.Natural)
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        unlimited <- timed method 1000 1
        Spec.assertBool s (snd unlimited > 4) ("asked before each playout but the first, unlimited: " <> show (snd unlimited))
        runs <- traverse (timed method 1) [1 .. 4]
        Spec.assertEqWith s "asked twice, out the second time: two playouts" (fmap snd runs) (2 <$ runs)
        Spec.assertBool s (Foldable.all (either (const False) (not . Foldable.null) . fst) runs) ("attacked in every seed: " <> show (fmap fst runs))
        cut <- traverse (timed method 0) [1 .. 4]
        Spec.assertEqWith s "asked once, out the first time: one playout, of declaring no attack" cut ((Right [], 1) <$ cut)

    Spec.it s "the search bot whose clock ran out after one playout, of declaring no attack, takes it even at a mistaken decision, flat or by an information-set tree" $ do
      (_, asked) <- openAttack s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 4, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 100, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          timed method seed = Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) (budget method) Weights.neutral Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) (pure (pure True))) asked) (S.seeded seed))
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        declared <- traverse (timed method) [1 .. 4]
        Spec.assertEqWith s "no attack in every seed" declared (Right [] <$ declared)

    Spec.it s "the information-set search bot declines an attack into an untapped blocker and open mana a pump spell in hand may punish, which the flat one makes" $ do
      asked <- intoOpenMana s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 48, SearchBudget.turns = 0, SearchBudget.prompts = 80, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          weights = Weights.neutral {Weights.theirs = (Weights.theirs Weights.neutral) {Features.life = 4}}
      -- One seed each: the case's cost is its playouts, and seeds 1 to 16
      -- all split this way at this budget, as 32 samples or 30 prompts
      -- do not.
      flatly <- searchedAt s (budget SearchMethod.Flat) weights asked 1
      Spec.assertBool s (not (Foldable.null flatly)) "the flat bot attacked"
      treed <- searchedAt s (budget SearchMethod.InformationSet) weights asked 1
      Spec.assertEqWith s "the information-set bot's attackers" treed []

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

-- A declaration of attackers from turn 3 on, every opponent of its declarer
-- at 1 life with every permanent tapped: the declarer and the prompt.
openAttack :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (PlayerId.PlayerId, Asked.Asked GameState.GameState [ObjectId.ObjectId])
openAttack s registry = do
  (gs, (decider, pid, candidates)) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
    Prompt.DeclareAttackers decider pid candidates | Choices.searchable asked decider pid (Choices.attacks candidates) -> Just (Asked.game asked, (decider, pid, candidates))
    _ -> Nothing
  let world = othersAtOneLife pid gs {GameState.objects = Map.map (\o -> if Object.owner o /= pid && Object.zone o == Zone.Battlefield then o {Object.tapped = TapState.Tapped} else o) (GameState.objects gs)}
  pure (pid, Asked.MkAsked [] world (Prompt.DeclareAttackers decider pid candidates))

-- Seat 1's declaration of attackers, offering its one Grizzly Bears, seat 2
-- controlling an untapped Grizzly Bears and Forest and holding a Blossoming
-- Defense and a Forest, with two more of each and a Grizzly Bears in its
-- library: CR 400.2 hides which two it holds.
intoOpenMana :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState [ObjectId.ObjectId])
intoOpenMana s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.settled "attacker" "Grizzly Bears", S.cardSetup "Forest"]) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob [S.settled "blocker" "Grizzly Bears", S.cardSetup "Forest"]) {Seat.hand = Seq.fromList (cards ["Blossoming Defense", "Forest"]), Seat.library = Seq.fromList (cards ["Forest", "Blossoming Defense", "Forest", "Grizzly Bears", "Blossoming Defense"])}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  attacker <- maybe (Spec.assertFailure s "no attacker") pure (Map.lookup (Label.MkLabel (Text.pack "attacker")) (Staged.objects built))
  pure (Asked.MkAsked [] (Staged.state built) (Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice [attacker]))

-- Alice's declaration of attackers at 3 life, offering her one Centaur
-- Courser, Bob at 20 life with a tapped Hill Giant.
swingBack :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState [ObjectId.ObjectId])
swingBack s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.settled "attacker" "Centaur Courser"]) {Seat.life = 3, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob [S.settled "giant" "Hill Giant"]) {Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  let named name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
      gs = Staged.state built
  attacker <- named "attacker"
  giant <- named "giant"
  pure (Asked.MkAsked [] gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) giant (GameState.objects gs)} (Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice [attacker]))

-- The search bot's answer at `budget` and `weights`, from `seed`.
searchedAt :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> SearchBudget.SearchBudget -> Weights.Weights -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedAt s budget weights asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget weights Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) asked) (S.seeded seed))

-- The search bot's answer, at a budget of 2 samples cut off after 40 prompts,
-- the neutral weights, from `seed`.
searched :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searched s = searchedMaking s 0

-- 'searched', making a mistake at this percent of its decisions.
searchedMaking :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Natural.Type.Natural -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedMaking s mistakes asked seed =
  let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = mistakes, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
   in either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget Weights.neutral Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) asked) (S.seeded seed))

-- The game with every player but `pid` at 1 life.
othersAtOneLife :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
othersAtOneLife pid gs = gs {GameState.players = Map.mapWithKey (\p player -> if p == pid then player else player {Player.life = 1}) (GameState.players gs)}
