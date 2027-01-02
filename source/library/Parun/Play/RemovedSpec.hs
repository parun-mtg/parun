{-# LANGUAGE Safe #-}

module Parun.Play.RemovedSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Removed as Removed
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Removed" $ do
  let listed = Text.unlines . fmap Text.pack
      name = CardName.MkCardName . Text.pack
      one = PlayerId.MkPlayerId 0
      two = PlayerId.MkPlayerId 1
      -- Fire // Ice's halves name one card.
      named x = if Set.member x fire || x == name "Fire // Ice" then fire else Set.singleton x
      fire = Set.fromList [name "Fire", name "Ice"]
      ban x = Removed.MkRemoved (Set.singleton (name x)) Map.empty
      took :: [(String, Maybe (Text.Text, Text.Text), Natural.Natural)] -> Removed.Removed
      took cards = Removed.MkRemoved Set.empty (Map.singleton one (fmap (\(x, at, n) -> Removed.MkTaken (named (name x)) at n) cards))
      without = Removed.without named
      deck = listed ["Format: constructed", "Commander", "1 Atraxa", "", "Deck", "4 Shock", "2 Fire // Ice", "50 Mountain", "", "Sideboard", "1 Shock", "3 Duress", "2 Opt (DOM) 60", "2 Opt (XLN) 65", "", "Draft Notes", "Shock {name: Opt}"]

  Spec.it s "CR 100.6a leaves a list nothing was removed from as it was" $
    Spec.assertEq s (without one (Removed.MkRemoved Set.empty (Map.singleton two [])) deck) deck

  Spec.it s "takes a banned card from both parts of either player's deck, the sideboard making up the main deck" $ do
    let less = listed ["Format: constructed", "Commander", "1 Atraxa", "", "Deck", "2 Fire // Ice", "50 Mountain", "3 Duress", "1 Opt (DOM) 60", "", "Sideboard", "1 Opt (DOM) 60", "2 Opt (XLN) 65", "", "Draft Notes", "Shock {name: Opt}"]
    Spec.assertEqWith s "the first's" (without one (ban "Shock") deck) less
    Spec.assertEqWith s "the second's" (without two (ban "Shock") deck) less

  Spec.it s "knows a card banned by either of its names, and a commander too" $ do
    let bare = listed ["Commander", "1 Atraxa", "", "Deck", "2 Fire // Ice", "3 Island"]
    Spec.assertEqWith s "a half" (without one (ban "Ice") bare) (listed ["Commander", "1 Atraxa", "", "Deck", "3 Island"])
    Spec.assertEqWith s "a commander" (without one (ban "Atraxa") bare) (listed ["Commander", "", "Deck", "2 Fire // Ice", "3 Island"])

  Spec.it s "leaves the main deck short where the sideboard runs out" $
    Spec.assertEq s (without one (ban "Shock") (listed ["Deck", "4 Shock", "3 Island", "", "Sideboard", "1 Opt"])) (listed ["Deck", "3 Island", "1 Opt", "", "Sideboard"])

  Spec.it s "takes cards out of one player's sideboard, those of the printing removed first" $ do
    let opts = took [("Opt", Just (Text.pack "XLN", Text.pack "65"), 1), ("Shock", Nothing, 1)]
    Spec.assertEqWith s "the one's" (drop 9 (Text.lines (without one opts deck))) (fmap Text.pack ["Sideboard", "3 Duress", "2 Opt (DOM) 60", "1 Opt (XLN) 65", "", "Draft Notes", "Shock {name: Opt}"])
    Spec.assertEqWith s "the other's" (without two opts deck) deck

  Spec.it s "takes a companion, and a card since swapped into the main deck, where the sideboard has none" $ do
    Spec.assertEqWith s "a companion" (without one (took [("Lurrus", Nothing, 1)]) (listed ["Deck", "3 Island", "", "Companion", "1 Lurrus"])) (listed ["Deck", "3 Island", "", "Companion"])
    Spec.assertEqWith s "the main deck" (without one (took [("Opt", Nothing, 1)]) (listed ["Deck", "1 Opt", "3 Island", "", "Sideboard", "2 Duress"])) (listed ["Deck", "3 Island", "1 Duress", "", "Sideboard", "1 Duress"])
