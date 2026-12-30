{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search.Contest, and the declarations of blockers of
-- Parun.Play.Search.Choices: which option the search bot takes from its
-- playouts' scores.
module Parun.SearchContestSpec where

import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.BotSpec as BotSpec
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Play.Search.Tree as Tree
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Search" $ do
    Spec.it s "CR 303.4a the search bot casts Wild Growth on its own Forest, not the opponent's, flat or by an information-set tree" $ do
      asked <- holdingAfterCombat s registry "Wild Growth" "Forest"
      let gs = Asked.game asked
          own = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Projection.View.controllerOf oid gs == Just S.alice) (Set.toList (GameState.battlefield gs))))
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (linedIn s 1 PlayOptions.budget {SearchBudget.method = method} gs) [1 .. 8]
        Spec.assertBool s (Foldable.all (maybe False ((\at -> not (Set.null at) && Set.isSubsetOf at own) . recipientsOf)) taken) ("Alice's Forest in every seed, " <> show method <> ": " <> show taken)

    Spec.it s "CR 303.4a the search bot casting Hero's Resolve enchants its own Grizzly Bears, not the opponent's, flat or by an information-set tree" $ do
      (gs, bears) <- resolveAtBears s registry
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- Maybe.catMaybes <$> traverse (linedIn s 1 (convinced method) gs) [1 .. 6]
        Spec.assertBool s (not (Foldable.null taken)) ("cast in some seed, " <> show method)
        Spec.assertEqWith s ("Alice's Bears, " <> show method) (fmap recipientsOf taken) (Set.singleton (Recipient.ToCreature bears) <$ taken)

    Spec.it s "an action's lead over passing stands where it is a standard error or more, a land play's on any, and the scores compared are of the rounds every option was played out in" $ do
      let standing = Contest.unconvincing 1
          rolling = Rollout.Acted Action.RollPlanarDie
      Spec.assertEqWith s "a lead in every world" (standing rolling [0, 0] [1, 3]) [1, 3]
      Spec.assertEqWith s "a lead in one world, a loss in the other" (standing rolling [0, 0] [-2, 5]) [0, 0]
      Spec.assertEqWith s "a land play's" (standing (Rollout.Acted (Action.Play Tree.unseenSlot Nothing)) [0, 0] [-2, 5]) [-2, 5]
      let choices :: NonEmpty.NonEmpty (Int, Action.Action)
          choices = (0, Action.Pass) :| [(1, Action.PutCompanionIntoHand), (2, Action.RollPlanarDie)]
          scores :: Map.Map Int (Seq.Seq Integer)
          scores = Map.fromList [(0, Seq.fromList [0, 0]), (1, Seq.fromList [2, 9]), (2, Seq.fromList [3])]
      taken <- either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Contest.settling (convinced SearchMethod.Flat) Rollout.Acted scores choices) (S.seeded 1))
      Spec.assertEqWith s "the best over the first round, the second cut short" taken Action.RollPlanarDie

    Spec.it s "the options leading after a budget's samples are played out further, the luckiest of them overtaken by the steadiest" $ do
      gs <- castingAtLife s registry [] [] [] 20
      let choices :: NonEmpty.NonEmpty Action.Action
          choices = Action.Pass :| [Action.PutCompanionIntoHand, Action.RollPlanarDie]
          -- A pass scores 0, the companion 9 then 0, the die 3.
          play _ tallies (index, _) = pure (Map.insertWith (flip (<>)) index (Seq.singleton (if index == 0 then 0 else if index == 2 then 3 else if Map.member index tallies then 0 else 9)) tallies)
          chosen finals = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Contest.contested PlayOptions.budget {SearchBudget.samples = 1, SearchBudget.finals = finals, SearchBudget.margin = 0} (pure False) (pure gs) play id Map.empty choices Rollout.Acted) (S.seeded 1))
      lucky <- chosen 0
      Spec.assertEqWith s "after one sample" lucky Action.PutCompanionIntoHand
      steady <- chosen 4
      Spec.assertEqWith s "after four more" steady Action.RollPlanarDie

    Spec.it s "only options the scores don't tell apart are played out further: none past a lead in every sample, one led in some until it is settled" $ do
      gs <- castingAtLife s registry [] [] [] 20
      let choices :: NonEmpty.NonEmpty Action.Action
          choices = Action.Pass :| [Action.PutCompanionIntoHand, Action.RollPlanarDie]
          -- The rounds each option is played out in, a pass scoring 0, the
          -- companion 5 and the die these, then 0.
          rounds die = do
            let score index before = case index of
                  0 -> 0
                  1 -> 5
                  _ -> Maybe.fromMaybe 0 (Maybe.listToMaybe (drop before die))
                play _ tallies (index, _) = do
                  Game.underneath (State.modify' (Map.insertWith (+) index (1 :: Int)))
                  pure (Map.insertWith (flip (<>)) index (Seq.singleton (score index (maybe 0 Seq.length (Map.lookup index tallies)))) tallies)
            (played, counted) <- State.runStateT (Except.runExceptT (State.evalStateT (Contest.contested PlayOptions.budget {SearchBudget.samples = 2, SearchBudget.finals = 9} (pure False) (pure gs) play id Map.empty choices Rollout.Acted) (S.seeded 1))) Map.empty
            taken <- either (Spec.assertFailure s . Text.unpack) pure played
            pure (taken, Map.elems counted)
      settled <- rounds [1, 1]
      Spec.assertEqWith s "a lead in every sample" settled (Action.PutCompanionIntoHand, [2, 2, 2])
      close <- rounds [6, 3]
      Spec.assertEqWith s "a lead in one of two, two standard errors after three more rounds" close (Action.PutCompanionIntoHand, [2, 5, 5])

    Spec.it s "the search bot casts Erratic Explosion at a Hill Giant its library kills four times in five, where two samples alone may pass" $ do
      gs <- holdingExplosion s registry
      asked <- alicesPriority s gs
      let passes budget = Foldable.length . filter (== Action.Pass) <$> traverse (searchedAt s budget Weights.neutral asked) [1 .. 24]
      further <- passes PlayOptions.budget
      Spec.assertEqWith s "passes at parun play's budget" further 0
      twice <- passes PlayOptions.budget {SearchBudget.finals = 0}
      Spec.assertBool s (twice > 0) "a pass with no further playouts"

    Spec.it s "the search bot making a mistake at every decision takes the option scored next below the best: no attack on an opponent at 1 life who has nothing untapped" $ do
      (_, asked) <- openAttack s registry
      declared <- traverse (searchedMaking s 100 asked) [1 .. 4]
      Spec.assertBool s (Foldable.all Foldable.null declared) ("held back in every seed: " <> show declared)

    Spec.it s "parun play's bot seats each search at their own budget: the seat making a mistake at every decision holds back, the other attacking" $ do
      (pid, asked) <- openAttack s registry
      let seat = PlayerId.unwrap pid + 1
          other = seat + 1
          mistaken = (PlayOptions.budget {SearchBudget.turns = 1000, SearchBudget.mistakes = 100}, Weights.neutral)
          answered bots seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Command.answerer (S.fixtureRegistry []) (const (pure Nothing)) (pure Nothing) (const (pure ())) (pure Map.empty) Aim.unkept (pure ()) Contest.unhurried (pure PlayOptions.none {PlayOptions.bots = Map.fromList bots}) Sample.known seat) asked) (S.seeded seed))
      careful <- traverse (answered [(seat, PlayOptions.bot), (other, mistaken)]) [1 .. 4]
      careless <- traverse (answered [(seat, mistaken), (other, PlayOptions.bot)]) [1 .. 4]
      Spec.assertBool s (not (Foldable.any Foldable.null careful)) ("attacked in every seed at its own budget: " <> show careful)
      Spec.assertBool s (Foldable.all Foldable.null careless) ("held back in every seed at its own budget: " <> show careless)

    Spec.it s "the search bot blocks a lone attacker at 1 life" $ do
      (gs, (decider, pid, blockers, attackers)) <- capturing s registry 3 "a declaration of blockers against one attacker" $ \asked -> case Asked.prompt asked of
        Prompt.DeclareBlockers decider pid blockers attackers | Foldable.length attackers == 1 && Choices.firstBlocks pid (Asked.game asked) && Choices.searchable asked decider pid (Choices.blocks blockers) -> Just (Asked.game asked, (decider, pid, blockers, attackers))
        _ -> Nothing
      declared <- traverse (searched s (Asked.MkAsked [] (atOneLife pid gs) (Prompt.DeclareBlockers decider pid blockers attackers))) [1 .. 4]
      Spec.assertBool s (Foldable.all (\declaration -> Foldable.all (\attacker -> Foldable.any (Set.member attacker) (Map.elems declaration)) attackers) declared) "blocked in every seed"

    Spec.it s "the search bot blocks both of two attackers with three creatures at 2 life, past the declarations it searches exhaustively" $ do
      (gs, decider, pid, blockers, attackers) <- maybe (Spec.assertFailure s "no declaration of blockers") pure . untilBlocks . State.runStateT Engine.resumeTurnBasedAction =<< twoIntoThree s registry
      Spec.assertBool s ((Foldable.length attackers + 1) ^ Foldable.length blockers > Choices.widest) "past the exhaustive declarations"
      declared <- traverse (searched s (Asked.MkAsked [] gs (Prompt.DeclareBlockers decider pid blockers attackers))) [1 .. 4]
      Spec.assertBool s (Foldable.all (\declaration -> Foldable.all (\attacker -> Foldable.any (Set.member attacker) (Map.elems declaration)) attackers) declared) ("both blocked in every seed: " <> show declared)

    Spec.it s "the search bot at 20 life lets a Spined Wurm through rather than throw a Raging Goblin away, and at 10 blocks it" $ do
      let declaring life = do
            (gs, decider, pid, blockers, attackers) <- facingBlocks s registry life ["Spined Wurm"] ["Raging Goblin"] [] []
            traverse (searchedAt s (fst PlayOptions.bot) Weights.neutral (Asked.MkAsked [] gs (Prompt.DeclareBlockers decider pid blockers attackers))) [1 .. 8]
      healthy <- declaring 20
      Spec.assertEqWith s "no block in any seed" healthy (Map.empty <$ healthy)
      pressed <- declaring 10
      Spec.assertBool s (not (Foldable.any Map.null pressed)) ("blocked in every seed: " <> show pressed)

    Spec.it s "a block is thrifty unless it loses a card for life alone, at a life total in no danger" $ do
      -- The blockers left in the declaration of all of them on the first
      -- attacker, or Nothing where it is dropped.
      let table :: [(String, Integer, [String], [String], [String], [String], Maybe Int)]
          table =
            [ ("a Goblin before a Wurm", 20, ["Spined Wurm"], ["Raging Goblin"], [], [], Just 0),
              ("at 11 life, 6 once hit", 11, ["Spined Wurm"], ["Raging Goblin"], [], [], Just 0),
              ("at 10 life, 5 once hit", 10, ["Spined Wurm"], ["Raging Goblin"], [], [], Just 1),
              ("a trade", 20, ["Grizzly Bears"], ["Grizzly Bears"], [], [], Just 1),
              ("a gang that kills the Wurm", 20, ["Spined Wurm"], ["Grizzly Bears", "Grizzly Bears"], [], [], Just 2),
              ("CR 702.16e a White Knight before a black creature", 20, ["Gravedigger"], ["White Knight"], [], [], Just 1),
              ("CR 603.6c a Doomed Traveler that leaves a Spirit", 20, ["Spined Wurm"], ["Doomed Traveler"], [], [], Just 1),
              ("CR 701.19a a Drudge Skeletons that may regenerate", 20, ["Spined Wurm"], ["Drudge Skeletons"], ["Swamp"], [], Just 1),
              ("a Drudge Skeletons without the mana", 20, ["Spined Wurm"], ["Drudge Skeletons"], [], [], Just 0),
              ("a Bears with a Giant Growth to cast", 20, ["Spined Wurm"], ["Grizzly Bears"], ["Forest"], ["Giant Growth"], Just 1),
              ("CR 702.29a a Goblin with a Barkhide Mauler to cycle", 20, ["Spined Wurm"], ["Raging Goblin"], ["Forest", "Forest"], ["Barkhide Mauler"], Just 0),
              ("a Goblin beside a Wall of Stone, which stays", 20, ["Spined Wurm"], ["Raging Goblin", "Wall of Stone"], [], [], Just 1),
              ("CR 509.1c a Goblin a Prized Unicorn has block", 20, ["Prized Unicorn"], ["Raging Goblin"], [], [], Just 1),
              ("CR 702.111b a Goblin a Wall of Stone needs beside it to block menace", 20, ["Boggart Brute"], ["Raging Goblin", "Wall of Stone"], [], [], Nothing)
            ]
      Foldable.for_ table $ \(what, life, attacking, blocking, lands, hand, expected) -> do
        (gs, _, pid, blockers, attackers) <- facingBlocks s registry life attacking blocking lands hand
        let declared = Map.fromList (fmap (\(blocker, _) -> (blocker, Set.fromList (take 1 attackers))) blockers)
        Spec.assertEqWith s (what <> ", offered") (Foldable.length blockers) (Foldable.length blocking)
        Spec.assertEqWith s what (fmap Foldable.length (Maybe.listToMaybe (Choices.thrifty pid gs [declared]))) expected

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

-- Alice's declaration of attackers with two Grizzly Bears, Bob at 2 life
-- with three: the game as built.
twoIntoThree :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
twoIntoThree s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      bears name = fmap (\i -> S.settled (name <> show i) "Grizzly Bears") [1 :: Int .. 3]
      alice = (S.battlefield S.alice (take 2 (bears "attacker"))) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob (bears "blocker")) {Seat.life = 2, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)

-- Bob's declaration of blockers at this life, Alice attacking with all her
-- creatures, his creatures untapped beside these lands and this hand.
facingBlocks :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Integer -> [String] -> [String] -> [String] -> [String] -> m (GameState.GameState, Decider.Decider, PlayerId.PlayerId, [(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId])
facingBlocks s registry life attacking blocking lands hand = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      settled side = zipWith (\i name -> S.settled (side <> show i) name) [1 :: Int ..]
      library = Seq.fromList (cards (replicate 5 "Forest"))
      alice = (S.battlefield S.alice (settled "attacker" attacking)) {Seat.library = library}
      bob = (S.battlefield S.bob (settled "blocker" blocking <> cards lands)) {Seat.life = life, Seat.hand = Seq.fromList (cards hand), Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  maybe (Spec.assertFailure s "no declaration of blockers") pure (untilBlocks (State.runStateT Engine.resumeTurnBasedAction gs))

-- The first declaration of blockers a program asks, every creature offered
-- attacking and every other prompt answered by its default.
untilBlocks :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (GameState.GameState, Decider.Decider, PlayerId.PlayerId, [(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId])
untilBlocks program = case program of
  Program.Then asked k -> case Asked.prompt asked of
    Prompt.DeclareBlockers decider pid blockers attackers -> Just (Asked.game asked, decider, pid, blockers, attackers)
    Prompt.DeclareAttackers _ _ offered -> untilBlocks (k offered)
    prompt -> untilBlocks (k (Replay.defaultAnswer prompt))
  Program.Return _ -> Nothing

-- Alice's board for casting a spell: `lands` on the battlefield and `hand`
-- in hand, Bob at `life` with `his` permanents, Alice holding priority.
castingAtLife :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> [String] -> Integer -> m GameState.GameState
castingAtLife s registry hand lands his life = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards lands)) {Seat.hand = Seq.fromList (cards hand), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob (fmap (\(n, name) -> S.settled ("his" <> show n) name) (zip [1 :: Int ..] his))) {Seat.life = life, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  pure gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}

-- Alice's postcombat main phase with three Mountains and Erratic Explosion
-- alone in hand, her library eight Hill Giants and two Ornithopters, Bob with
-- a Hill Giant.
holdingExplosion :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
holdingExplosion s registry = do
  let cards :: [String] -> Seq.Seq Placement.Placement
      cards = Seq.fromList . fmap S.cardSetup
      alice = (S.battlefield S.alice (fmap S.cardSetup (replicate 3 "Mountain"))) {Seat.hand = cards ["Erratic Explosion"], Seat.library = cards (replicate 8 "Hill Giant" <> replicate 2 "Ornithopter")}
      bob = (S.battlefield S.bob [S.settled "giant" "Hill Giant"]) {Seat.library = cards (replicate 6 "Forest")}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice Phase.PostcombatMain)

-- The search bot's budget unless told otherwise, by `method`, with finals.
convinced :: SearchMethod.SearchMethod -> SearchBudget.SearchBudget
convinced method = PlayOptions.budget {SearchBudget.finals = 2, SearchBudget.method = method}

-- 'holding' in her postcombat main phase, the last chance this turn to cast
-- it, two of `land` untapped.
holdingAfterCombat :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> m (Asked.Asked GameState.GameState Action.Action)
holdingAfterCombat s registry card land = holding s registry card (replicate 2 land) land Phase.PostcombatMain

-- Alice's priority decision in `phase` of her turn, `lands` untapped and
-- `card` alone in hand, Bob with one of `land`, which fills both libraries.
holding :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> String -> Phase.Phase -> m (Asked.Asked GameState.GameState Action.Action)
holding s registry card lands land phase = do
  let library = Seq.fromList (replicate 5 (S.cardSetup land))
      alice = (S.battlefield S.alice (fmap S.cardSetup lands)) {Seat.hand = Seq.singleton (S.cardSetup card), Seat.library = library}
      bob = (S.battlefield S.bob [S.cardSetup land]) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice phase)
  alicesPriority s gs

-- Alice's priority decision on this board, hers to make first.
alicesPriority :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> m (Asked.Asked GameState.GameState Action.Action)
alicesPriority s gs = do
  let first :: (Stack.HasCallStack) => Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      first program = case program of
        Program.Then asked k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction decider pid menu <- Asked.prompt asked, pid == S.alice -> pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
        _ -> Spec.assertFailure s "Alice is asked to act"
  first (State.runStateT Engine.resumePriority gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}})

-- Alice's board for Hero's Resolve: two Plains and a Grizzly Bears, Bob with
-- a Grizzly Bears, and the id of hers.
resolveAtBears :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId)
resolveAtBears s registry = do
  let alice = (S.battlefield S.alice [S.cardSetup "Plains", S.cardSetup "Plains", S.settled "bears" "Grizzly Bears"]) {Seat.hand = Seq.singleton (S.cardSetup "Hero's Resolve"), Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Plains"))}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears"]) {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  bears <- maybe (Spec.assertFailure s "no Grizzly Bears") pure (Map.lookup (Label.MkLabel (Text.pack "bears")) (Staged.objects built))
  let gs = Staged.state built
  pure (gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}, bears)

-- Every recipient a line's targets name.
recipientsOf :: [Step.Step] -> Set.Set Recipient.Recipient
recipientsOf = foldMap (\step -> case step of Step.Targeted targets -> Set.unions (Map.elems targets); _ -> Set.empty)

-- Alice's answers to her modes, costs, optional additional costs, splices,
-- values of X, announced numbers of targets and first `aims` choices of targets in the
-- game played on from `gs`'s priority decision (Engine.resumePriority),
-- through the last of those, Alice the search bot at `budget` keeping the line
-- it chose, Bob the random bot, from `seed`; Nothing if that many choices of
-- targets of hers are not asked within 200 prompts.
linedIn :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Natural.Type.Natural -> SearchBudget.SearchBudget -> GameState.GameState -> Word.Word32 -> m (Maybe [Step.Step])
linedIn s aims budget gs seed =
  let lifted :: Registry.Registry (State.StateT Aim.Kept m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      searcher = Search.search lifted budget Weights.neutral Sample.known (pure []) (pure Sample.blank) (Aim.MkAim (Game.underneath State.get) (Game.underneath . State.put)) (pure ()) Contest.unhurried
      seats = Game.consulting lifted (Map.fromList [(S.alice, searcher), (S.bob, Game.bot lifted)])
      go :: Int -> Natural.Type.Natural -> [Step.Step] -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play (State.StateT Aim.Kept m) (Maybe [Step.Step])
      go left more taken program = case program of
        Program.Then asked k
          | left > 0 -> case Asked.prompt asked of
              Prompt.ChooseTargets _ chooser _ _
                | chooser == S.alice ->
                    Answerer.unwrap seats asked >>= \targets ->
                      if more <= 1 then pure (Just (reverse (Step.Targeted targets : taken))) else go (left - 1) (more - 1) (Step.Targeted targets : taken) (k targets)
              Prompt.ChooseModes _ chooser _ _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \modes -> go (left - 1) more (Step.Moded modes : taken) (k modes)
              Prompt.AnnounceTargets _ chooser _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \counts -> go (left - 1) more (Step.Announced counts : taken) (k counts)
              Prompt.ChooseCost _ chooser _ _ _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \candidate -> go (left - 1) more (Step.Costed candidate : taken) (k candidate)
              Prompt.ChooseKicker _ chooser _ keyword which _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \times -> go (left - 1) more (Step.Kicked keyword which times : taken) (k times)
              Prompt.ChooseSplice _ chooser _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \cards -> go (left - 1) more (Step.Spliced cards : taken) (k cards)
              Prompt.ChooseX _ chooser _ slot _ _
                | chooser == S.alice ->
                    Answerer.unwrap seats asked >>= \value ->
                      go
                        (left - 1)
                        more
                        ( ( do
                              XDecision.Announces n <- [value]
                              pure (Step.Valued slot n)
                          )
                            <> taken
                        )
                        (k value)
              _ -> Answerer.unwrap seats asked >>= go (left - 1) more taken . k
        _ -> pure Nothing
   in either (Spec.assertFailure s . Text.unpack) pure =<< State.evalStateT (Except.runExceptT (State.evalStateT (go (200 :: Int) aims [] (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) Aim.nothingKept

-- The search bot's answer at `budget` and `weights`, from `seed`.
searchedAt :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> SearchBudget.SearchBudget -> Weights.Weights -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedAt s budget weights asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget weights Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) asked) (S.seeded seed))

-- The search bot's answer, at a budget of 2 samples cut off after 14 prompts,
-- the neutral weights, from `seed`.
searched :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searched s = searchedMaking s 0

-- 'searched', making a mistake at this percent of its decisions.
searchedMaking :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Natural.Type.Natural -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedMaking s mistakes asked seed =
  let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = mistakes, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
   in either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget Weights.neutral Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) asked) (S.seeded seed))

-- The game with every player but `pid` at 1 life.
othersAtOneLife :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
othersAtOneLife pid gs = gs {GameState.players = Map.mapWithKey (\p player -> if p == pid then player else player {Player.life = 1}) (GameState.players gs)}

-- The game with `pid` at 1 life.
atOneLife :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
atOneLife pid gs = gs {GameState.players = Map.adjust (\player -> player {Player.life = 1}) pid (GameState.players gs)}
