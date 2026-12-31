{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search.Aim: the announcements and targets the search bot
-- searches beside a priority action.
module Parun.SearchAimSpec where

import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.XDecision as XDecision

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Search" $ do
    Spec.it s "CR 601.2c the search bot casting Shock with an opponent at 2 life aims it at them, flat or by an information-set tree" $ do
      gs <- shockAtTwo s registry 1
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
      flatly <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "Shock at Bob in every seed, flat" flatly (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ flatly)
      treed <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "Shock at Bob in every seed, by the tree" treed (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ treed)

    Spec.it s "CR 603.3d the search bot casting Shock beside Rockslide Sorcerer with an opponent at 3 life aims both Shock and the Sorcerer's trigger at them, flat or by an information-set tree" $ do
      gs <- shockBesideSorcerer s registry
      -- Prompts enough for the lethal line to resolve and too few for any
      -- other to win: one sample tells them apart.
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 11, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just [Set.singleton (Recipient.ToPlayer S.bob), Set.singleton (Recipient.ToPlayer S.bob)]
          aimedAt line = do
            Step.Targeted targets <- line
            pure (Set.unions (Map.elems targets))
      flatly <- traverse (fmap (fmap aimedAt) . linedIn s 2 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "Shock, then the trigger, at Bob in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap aimedAt) . linedIn s 2 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "Shock, then the trigger, at Bob in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 601.2b the search bot casting Abrade chooses its damage mode and aims it at the Grizzly Bears rather than destroy the Ornithopter, flat or by an information-set tree" $ do
      (gs, bears) <- abradeAtBears s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 4, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just ([Seq.singleton (ModeIndex.MkModeIndex 0)], [] :: [Natural.Type.Natural], Set.singleton (Recipient.ToCreature bears))
      flatly <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "Abrade's damage at the Bears in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "Abrade's damage at the Bears in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 601.2c the search bot casting Forked Bolt with an opponent at 2 life announces one target and aims it at them, flat or by an information-set tree" $ do
      gs <- forkedBoltAtTwo s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just ([], [1 :: Natural.Type.Natural], Set.singleton (Recipient.ToPlayer S.bob))
      flatly <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "one target, Bob, in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "one target, Bob, in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 601.2b the search bot casting Fireblast with both its costs payable and an opponent at 4 life aims it at them past its choice of cost, flat or by an information-set tree" $ do
      gs <- castingAtLife s registry ["Fireblast"] (replicate 6 "Mountain") ["Grizzly Bears"] 4
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just (True, Set.singleton (Recipient.ToPlayer S.bob))
          costed line =
            ( not
                ( Foldable.null
                    ( do
                        Step.Costed _ <- line
                        pure ()
                    )
                ),
              recipientsOf line
            )
      flatly <- traverse (fmap (fmap costed) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "a cost chosen, then Bob, in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap costed) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "a cost chosen, then Bob, in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 601.2b the search bot casting Burst Lightning with five Mountains and an opponent at 4 life kicks it and aims it at them, flat or by an information-set tree" $ do
      gs <- castingAtLife s registry ["Burst Lightning"] (replicate 5 "Mountain") ["Grizzly Bears"] 4
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just ([1 :: Natural.Type.Natural], Set.singleton (Recipient.ToPlayer S.bob))
          kicked line =
            ( do
                Step.Kicked _ _ (KickerDecision.Pays times) <- line
                pure times,
              recipientsOf line
            )
      flatly <- traverse (fmap (fmap kicked) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "kicked once, at Bob, in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap kicked) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "kicked once, at Bob, in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 702.47a the search bot casting Glacial Ray with four Mountains, another Glacial Ray in hand and an opponent at 4 life splices the other onto it and aims both at them, flat or by an information-set tree" $ do
      gs <- castingAtLife s registry ["Glacial Ray", "Glacial Ray"] (replicate 4 "Mountain") [] 4
      -- Prompts enough for the lethal line to resolve and too few for any
      -- other to win: one sample tells them apart.
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 11, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just ([1 :: Int], Set.singleton (Recipient.ToPlayer S.bob))
          spliced line =
            ( do
                Step.Spliced cards <- line
                pure (Foldable.length cards),
              recipientsOf line
            )
      flatly <- traverse (fmap (fmap spliced) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "one card spliced, at Bob, in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap spliced) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "one card spliced, at Bob, in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 702.42a the search bot casting Dream's Grip with two Islands searches it entwined and not" $ do
      steps <- castLines s =<< castingAtLife s registry ["Dream's Grip"] (replicate 2 "Island") ["Grizzly Bears"] 20
      Spec.assertEqWith
        s
        "both answers searched"
        ( Set.fromList
            ( do
                Step.Entwined entwined <- steps
                pure entwined
            )
        )
        (Set.fromList [EntwineDecision.Declines, EntwineDecision.Entwines])

    Spec.it s "CR 702.27a the search bot casting Elvish Fury with five Forests searches it bought back and not" $ do
      steps <- castLines s =<< castingAtLife s registry ["Elvish Fury"] (replicate 5 "Forest") ["Grizzly Bears"] 20
      Spec.assertEqWith
        s
        "both answers searched"
        ( Set.fromList
            ( do
                Step.BoughtBack bought <- steps
                pure bought
            )
        )
        (Set.fromList [BuybackDecision.Declines, BuybackDecision.BuysBack])

    Spec.it s "CR 702.132a the search bot casting Magma Hellion with seven Mountains searches it asking the opponent to assist and not" $ do
      steps <- castLines s =<< castingAtLife s registry ["Magma Hellion"] (replicate 7 "Mountain") ["Grizzly Bears"] 20
      Spec.assertEqWith
        s
        "both answers searched"
        ( Set.fromList
            ( do
                Step.Assisted assistant <- steps
                pure assistant
            )
        )
        (Set.fromList [Nothing, Just S.bob])

    Spec.it s "CR 107.3a the search bot casting Blaze with four Mountains and an opponent at 3 life announces X = 3 and aims it at them, flat or by an information-set tree" $ do
      gs <- castingAtLife s registry ["Blaze"] (replicate 4 "Mountain") ["Grizzly Bears"] 3
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          expected = Just ([3 :: Natural.Type.Natural], Set.singleton (Recipient.ToPlayer S.bob))
          valued line =
            ( do
                Step.Valued _ value <- line
                pure value,
              recipientsOf line
            )
      flatly <- traverse (fmap (fmap valued) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "X = 3, at Bob, in every seed, flat" flatly (expected <$ flatly)
      treed <- traverse (fmap (fmap valued) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "X = 3, at Bob, in every seed, by the tree" treed (expected <$ treed)

    Spec.it s "CR 601.2c the search bot casting Shock with an opponent at 2 life beside sixteen Grizzly Bears aims it at them, past the lines it searches at its priority decision, flat or by an information-set tree" $ do
      gs <- shockAtTwo s registry 16
      -- Prompts enough for the lethal line to resolve and too few for any
      -- other to win: one sample tells them apart.
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 6, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
      steps <- castLines s gs
      Spec.assertBool s (Foldable.null steps) "no line searched at the priority decision"
      flatly <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "Shock at Bob in every seed, flat" flatly (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ flatly)
      treed <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "Shock at Bob in every seed, by the tree" treed (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ treed)

    Spec.it s "CR 601.2c the search bot casting Boulderfall beside ten Grizzly Bears plays out each single target and none of the sets of three" $ do
      -- Whether the choice of that many targets is played out: `breathe`
      -- fails at the first prompt a playout answers.
      gs <- castingAtLife s registry ["Boulderfall"] (replicate 8 "Mountain") (replicate 10 "Grizzly Bears") 20
      let playedOut count = do
            (action, steps, asked) <- maybe (Spec.assertFailure s "no choice of targets") pure (targetsAsked count gs)
            let held = Aim.MkAiming {Aim.decisionGame = gs, Aim.decisionAction = action, Aim.stepsAnswered = steps, Aim.stepsAhead = []}
                searcher = Search.search (S.fixtureRegistry []) PlayOptions.budget Weights.neutral Sample.known (pure []) (pure Sample.blank) (Aim.MkAim (pure Aim.nothingKept {Aim.aiming = Just held}) (const (pure ()))) (Trans.lift (Except.throwE (Text.pack "a playout"))) Contest.unhurried
            answered <- Except.runExceptT (State.evalStateT (Answerer.unwrap searcher asked) (S.seeded 1))
            pure (fmap (fmap Set.size . Map.elems) answered)
      three <- playedOut 3
      Spec.assertEqWith s "three targets taken with no playout" three (Right [3])
      one <- playedOut 1
      Spec.assertEqWith s "one target played out" one (Left (Text.pack "a playout"))

-- Alice in her precombat main phase with an untapped Mountain and a Shock
-- in hand; Bob at 2 life with this many Grizzly Bears, his hand empty: the
-- game as built.
shockAtTwo :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
shockAtTwo s registry bears = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.cardSetup "Mountain"]) {Seat.hand = Seq.fromList (cards ["Shock"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob (fmap (\n -> S.settled ("his" <> show n) "Grizzly Bears") [1 .. bears])) {Seat.life = 2, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)

-- Alice's board for Shock beside Rockslide Sorcerer: a Mountain and the
-- Sorcerer, Shock in hand, Bob at 3 life with no permanents.
shockBesideSorcerer :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
shockBesideSorcerer s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.cardSetup "Mountain", S.settled "sorcerer" "Rockslide Sorcerer"]) {Seat.hand = Seq.fromList (cards ["Shock"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob []) {Seat.life = 3, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)

-- Alice's board for Abrade: two Mountains and Abrade in hand, Bob's
-- Grizzly Bears and Ornithopter, and the Bears' id.
abradeAtBears :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId)
abradeAtBears s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards ["Mountain", "Mountain"])) {Seat.hand = Seq.fromList (cards ["Abrade"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob [S.settled "bears" "Grizzly Bears", S.settled "thopter" "Ornithopter"]) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  bears <- maybe (Spec.assertFailure s "no Grizzly Bears") pure (Map.lookup (Label.MkLabel (Text.pack "bears")) (Staged.objects built))
  pure (Staged.state built, bears)

-- Alice's board for Forked Bolt: a Mountain and Forked Bolt in hand, Bob at
-- 2 life with Grizzly Bears.
forkedBoltAtTwo :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
forkedBoltAtTwo s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.cardSetup "Mountain"]) {Seat.hand = Seq.fromList (cards ["Forked Bolt"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears"]) {Seat.life = 2, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)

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

-- Alice's first cast at her priority decision, her announcement of that many
-- targets for each slot, and the choice of targets it leads to.
targetsAsked :: Natural.Type.Natural -> GameState.GameState -> Maybe (Action.Action, [Step.Step], Asked.Asked GameState.GameState Step.Targets)
targetsAsked count gs =
  let go :: Maybe Action.Action -> [Step.Step] -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Action.Action, [Step.Step], Asked.Asked GameState.GameState Step.Targets)
      go taken steps program = case program of
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.Concede _ -> go taken steps (k Concession.Continues)
          Prompt.ChooseAction _ _ menu | action : _ <- filter isCast menu -> go (Just action) steps (k action)
          Prompt.AnnounceTargets _ _ _ offers -> let counts = count <$ offers in go taken (steps <> [Step.Announced counts]) (k counts)
          Prompt.ChooseTargets decider chooser oid offered -> fmap (\action -> (action, steps, Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseTargets decider chooser oid offered))) taken
          _ -> Nothing
        Program.Return _ -> Nothing
   in go Nothing [] (State.runStateT Engine.resumePriority gs)

-- Every step of every line Aim.aimed searches beside Alice's first cast
-- offered at the priority decision restarted in `gs`.
castLines :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> m [Step.Step]
castLines s gs =
  let first :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe [Step.Step]
      first program = case program of
        Program.Then asked _ k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction _ pid menu <- Asked.prompt asked,
            pid == S.alice,
            action : _ <- filter isCast menu ->
              Just (foldMap (foldMap NonEmpty.toList . snd) (Aim.aimed S.alice (Asked.game asked) action))
        _ -> Nothing
   in maybe (Spec.assertFailure s "Alice is asked to act, a cast offered") pure (first (State.runStateT Engine.resumePriority gs))

-- Every recipient a line's targets name.
recipientsOf :: [Step.Step] -> Set.Set Recipient.Recipient
recipientsOf = foldMap (\step -> case step of Step.Targeted targets -> Set.unions (Map.elems targets); _ -> Set.empty)

-- A line's modes chosen, numbers of targets announced, and recipients.
answersOf :: [Step.Step] -> ([Seq.Seq ModeIndex.ModeIndex], [Natural.Type.Natural], Set.Set Recipient.Recipient)
answersOf line =
  ( do
      Step.Moded modes <- line
      pure modes,
    do
      Step.Announced counts <- line
      Map.elems counts,
    recipientsOf line
  )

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
        Program.Then asked _ k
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

-- Whether an action casts a spell.
isCast :: Action.Action -> Bool
isCast action = case action of
  Action.Cast {} -> True
  _ -> False
