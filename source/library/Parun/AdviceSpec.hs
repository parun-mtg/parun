{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Advice: what the search bot would do at a prompt a person
-- is asked.
module Parun.AdviceSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Play.Advice as Advice
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Registry as Registry
import qualified Parun.SearchAimSpec as SearchAimSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Weights as Weights

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Advice" $ do
  Spec.it s "CR 400.2 a card chosen from an opponent's unseen hand is chosen alike whatever they hold" $ do
    bear <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    let holding one two =
          let (first, g1) = S.addHandCard one S.bob (Setup.emptyGame S.bothPlayers)
              (second, g2) = S.addHandCard two S.bob g1
           in Asked.MkAsked [] g2 (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice [first, second] 1 Seq.empty)
        meta = Sample.inferred [] ((1, Deck.fromCards (Map.fromList [(bear, 4), (forest, 4)])) :| [])
        asked board = traverse (\seed -> advising s PlayOptions.budget meta Aim.nothingKept seed board) seeds
    bearFirst <- asked (holding bear forest)
    forestFirst <- asked (holding forest bear)
    Spec.assertEqWith s "the same cards, seed by seed" bearFirst forestFirst
    peeking <- traverse (peeked s meta) [holding bear forest, holding forest bear]
    Spec.assertBool s (Set.size (Set.fromList peeking) == 2) "the bot put the prompt over the game itself tells the hands apart"

  Spec.it s "CR 701.23a a card found in the seat's own library is chosen by what it is" $ do
    bear <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    let filled = Foldable.foldr (\printing (oids, g) -> let (oid, g') = S.addLibraryCard printing S.alice g in (oid : oids, g')) ([], Setup.emptyGame S.bothPlayers) [bear, bear, forest, bear, bear]
        board = Asked.MkAsked [] (snd filled) (Prompt.Search (Decider.MkDecider S.alice) S.alice (fst filled) 1)
    best <- peeked s Sample.known board
    found <- traverse (\seed -> advising s PlayOptions.budget Sample.known Aim.nothingKept seed board) seeds
    Spec.assertEqWith s "the one Forest, in every seed" found (best <$ seeds)

  Spec.it s "CR 601.2c a Shock its player cast, an opponent at 2 life, is aimed at them as the bot's own would be" $ do
    gs <- SearchAimSpec.shockAtTwo s registry 1
    let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
        recipients targets = Set.unions (Map.elems targets)
    (kept, asked) <- maybe (Spec.assertFailure s "Shock's targets asked") pure (aiming gs)
    followed <- traverse (\seed -> recipients <$> advising s budget Sample.known kept seed asked) seeds
    Spec.assertEqWith s "at Bob, in every seed" followed (Set.singleton (Recipient.ToPlayer S.bob) <$ seeds)
    unfollowed <- traverse (\seed -> recipients <$> advising s budget Sample.known Aim.nothingKept seed asked) seeds
    Spec.assertBool s (unfollowed /= followed) "with no line to follow, not so in every seed"

seeds :: [Word.Word32]
seeds = [1 .. 8]

-- Alice's advice at the prompt, at this budget, dealing by `prior`.
advising :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> SearchBudget.SearchBudget -> Sample.Prior -> Aim.Kept -> Word.Word32 -> Asked.Asked GameState.GameState r -> m r
advising s budget prior kept seed asked =
  Advice.advise (S.fixtureRegistry []) (budget, Weights.neutral) prior Sample.blank kept (pure ()) Contest.unhurried (S.seeded seed) S.alice asked >>= either (Spec.assertFailure s . Text.unpack) pure

-- The search bot's answer to the prompt over the game itself.
peeked :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Sample.Prior -> Asked.Asked GameState.GameState r -> m r
peeked s prior asked =
  Game.playing (S.seeded 1) (Answerer.unwrap (Search.search (S.fixtureRegistry []) PlayOptions.budget Weights.neutral prior (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) asked) >>= either (Spec.assertFailure s . Text.unpack) pure

-- Alice's first choice of targets once she casts a spell at her priority in
-- `gs`, and what the bot would keep in her place by then.
aiming :: GameState.GameState -> Maybe (Aim.Kept, Asked.Asked GameState.GameState Step.Targets)
aiming gs =
  let go :: Aim.Kept -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Aim.Kept, Asked.Asked GameState.GameState Step.Targets)
      go kept program = case program of
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.Concede _ -> go (Advice.followed asked Concession.Continues kept) (k Concession.Continues)
          Prompt.ChooseAction _ _ menu | action : _ <- filter isCast menu -> go (Advice.followed asked action kept) (k action)
          Prompt.ChooseTargets {} -> Just (kept, asked)
          _ -> Nothing
        Program.Return _ -> Nothing
      isCast action = case action of
        Action.Cast {} -> True
        _ -> False
   in go Aim.nothingKept (State.runStateT Engine.resumePriority gs)
