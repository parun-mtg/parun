{-# LANGUAGE Safe #-}

module Parun.Play.BankedSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Banked as Banked
import qualified Parun.Play.Removed as Removed
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Banked" $ do
  let listed = Text.unlines . fmap Text.pack
      one = PlayerId.MkPlayerId 0
      two = PlayerId.MkPlayerId 1
      banks :: Natural.Natural -> Map.Map PlayerId.PlayerId [Removed.Taken]
      banks n = Map.singleton one [Removed.MkTaken (Set.singleton (CardName.MkCardName (Text.pack "Memory Bank"))) (Just (Text.pack "CMB2", Text.pack "24")) n]
      into = Banked.into Set.singleton
      deck = listed ["Deck", "2 Memory Bank", "1 Memory Bank (CMB2) 24", "57 Island", "", "Sideboard", "1 Memory Bank", "3 Duress"]

  Spec.it s "moves a player's banked cards to their own section, out of the main deck first and by printing" $ do
    Spec.assertEqWith s "two" (into one (banks 2) deck) (listed ["Deck", "1 Memory Bank", "57 Island", "", "Sideboard", "1 Memory Bank", "3 Duress", "", "Banked", "1 Memory Bank", "1 Memory Bank (CMB2) 24"])
    Spec.assertEqWith s "the other player's" (into two (banks 2) deck) deck

  Spec.it s "adds the next game's to those already banked" $
    Spec.assertEq s (into one (banks 1) (listed ["Deck", "1 Memory Bank", "", "Banked", "1 Memory Bank"])) (listed ["Deck", "", "Banked", "1 Memory Bank", "1 Memory Bank"])

  Spec.it s "takes one from the sideboard, where a wish found it, or from no line of the list" $ do
    Spec.assertEqWith s "the sideboard" (into one (banks 1) (listed ["Deck", "3 Island", "", "Sideboard", "1 Memory Bank"])) (listed ["Deck", "3 Island", "", "Sideboard", "", "Banked", "1 Memory Bank"])
    Spec.assertEqWith s "no line" (into one (banks 1) (listed ["Deck", "3 Island"])) (listed ["Deck", "3 Island", "", "Banked", "1 Memory Bank (CMB2) 24"])
