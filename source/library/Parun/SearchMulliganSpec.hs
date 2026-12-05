{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Mulligan, and Parun.Play.Search's mulligans by it: whether
-- the search bot keeps a hand, and which of its cards it bottoms.
module Parun.SearchMulliganSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.BotSpec as BotSpec
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Mulligan as Mulligan
import qualified Parun.Play.Search as Search
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Search mulligan" $ do
  Spec.it s "CR 103.5 the search bot takes a mulligan on seven cards holding no land, one or six" $ do
    none <- decided s registry 0 ["Shock", "Shock", "Lightning Bolt", "Lightning Bolt", "Grizzly Bears", "Giant Growth", "Craw Wurm"]
    one <- decided s registry 0 ["Mountain", "Shock", "Shock", "Lightning Bolt", "Lightning Bolt", "Grizzly Bears", "Craw Wurm"]
    six <- decided s registry 0 ["Mountain", "Mountain", "Mountain", "Mountain", "Mountain", "Mountain", "Shock"]
    Spec.assertEqWith s "no land" (fst none) MulliganDecision.Mulligan
    Spec.assertEqWith s "one land" (fst one) MulliganDecision.Mulligan
    Spec.assertEqWith s "six lands" (fst six) MulliganDecision.Mulligan

  Spec.it s "CR 103.5 the search bot keeps three lands making the colour of a cheap spell, and not three making none" $ do
    kept <- decided s registry 0 ["Mountain", "Mountain", "Mountain", "Shock", "Lightning Bolt", "Giant Growth", "Craw Wurm"]
    offColour <- decided s registry 0 ["Island", "Island", "Island", "Shock", "Lightning Bolt", "Giant Growth", "Craw Wurm"]
    Spec.assertEqWith s "Mountains" (fst kept) MulliganDecision.Keep
    Spec.assertEqWith s "Islands" (fst offColour) MulliganDecision.Mulligan

  Spec.it s "CR 103.5 the search bot keeps any hand of five" $ do
    five <- decided s registry 0 ["Shock", "Shock", "Lightning Bolt", "Lightning Bolt", "Craw Wurm"]
    owed <- decided s registry 2 ["Shock", "Shock", "Lightning Bolt", "Lightning Bolt", "Craw Wurm", "Craw Wurm", "Giant Growth"]
    Spec.assertEqWith s "five cards" (fst five) MulliganDecision.Keep
    Spec.assertEqWith s "seven cards, two owed" (fst owed) MulliganDecision.Keep

  Spec.it s "CR 103.5 the search bot bottoms a land of five beside two spells" $ do
    (_, bottomed) <- decided s registry 1 ["Mountain", "Mountain", "Mountain", "Mountain", "Mountain", "Shock", "Lightning Bolt"]
    Spec.assertEqWith s "bottomed" bottomed ["Mountain"]

  Spec.it s "CR 103.5 the search bot bottoms the spell of highest mana value of five beside two lands" $ do
    (_, bottomed) <- decided s registry 1 ["Craw Wurm", "Mountain", "Forest", "Shock", "Grizzly Bears", "Giant Growth", "Lightning Bolt"]
    Spec.assertEqWith s "bottomed" bottomed ["Craw Wurm"]

  Spec.it s "CR 103.5 the search bot keeps an opening seven of three Forests and four Grizzly Bears, in every seed" $ do
    matchup <- BotSpec.sevens s registry
    let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.method = SearchMethod.Flat}
        seats :: Map.Map PlayerId.PlayerId (Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play Identity.Identity))
        seats = Map.fromList [(S.alice, Search.search (S.fixtureRegistry []) budget Weights.neutral Search.known (pure []) (pure Search.blank) Search.unkept (pure ()) Search.unhurried), (S.bob, Game.goldfish (S.fixtureRegistry []))]
        declared seed = case Identity.runIdentity (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] seats (S.seeded seed) Map.empty Nothing matchup) of
          Right (_, gs) -> pure (declarations S.alice gs)
          Left reason -> Spec.assertFailure s ("finished: " <> Text.unpack reason)
    Monad.forM_ [1 .. 6] $ \seed -> do
      kept <- declared seed
      Spec.assertEqWith s ("seed " <> show seed) kept [MulliganDeclared.MkMulliganDeclared S.alice MulliganDecision.Keep 0]

-- | The search bot's policy over a hand of these pool cards, owing `owed` to
-- the bottom: its decision, and the names of the cards it bottoms.
decided :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Natural.Natural -> [String] -> m (MulliganDecision.MulliganDecision, [String])
decided s registry owed names = do
  printings <- traverse (\name -> (,) name <$> S.printingOf s registry name) names
  let (held, gs) = List.foldl' (\(acc, board) (name, printing) -> let (oid, board') = S.addHandCard printing S.alice board in (acc <> [(oid, name)], board')) ([], Setup.emptyGame S.bothPlayers) printings
      (decision, bottomed) = Mulligan.policy gs owed (fmap fst held)
      named oid = Maybe.fromMaybe (show oid) (lookup oid held)
  pure (decision, fmap named bottomed)

-- | Every mulligan declaration `pid` made in `gs`'s game.
declarations :: PlayerId.PlayerId -> GameState.GameState -> [MulliganDeclared.MulliganDeclared]
declarations pid gs = do
  logged <- foldMap (Foldable.toList . PastTurn.events) (History.pastTurns (GameState.history gs)) <> Foldable.toList (TurnRegisters.events (GameState.turn gs))
  GameEvent.MulliganDeclared declared <- [LoggedEvent.event logged]
  Monad.guard (MulliganDeclared.player declared == pid)
  pure declared
