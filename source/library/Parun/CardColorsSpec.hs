{-# LANGUAGE Safe #-}

module Parun.CardColorsSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Printing as Printing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "CardColors" $ do
  Spec.it s "a card is castable in colours that pay every symbol of its cost" $ do
    let castable colors name = not . Foldable.null . CardColors.castableFaces (Set.fromList colors) <$> S.cardOf s registry name
        checks expected colors names = Foldable.for_ names $ \name -> do
          found <- castable colors name
          Spec.assertEqWith s (name <> " in " <> show colors) found expected
        whiteBlue = [Color.White, Color.Blue]
    checks True whiteBlue ["Savannah Lions", "Kitchen Finks", "Ornithopter", "Mutagenic Growth", "Spectral Procession", "Fire", "Unsummon"]
    checks False whiteBlue ["Grizzly Bears", "Vindicate", "Boros Charm", "Icehide Golem", "Island", "Ancestral Vision"]
    checks False [Color.Black] ["Kitchen Finks", "Fire"]

  Spec.it s "a land makes the colours its types and its free mana abilities say" $ do
    let checks (name, colors) = do
          card <- S.cardOf s registry name
          Spec.assertEqWith s name (CardColors.landColors (Printing.ofCard card)) (Set.fromList colors)
    Foldable.traverse_
      checks
      [ ("Island", [Color.Blue]),
        ("Jungle Hollow", [Color.Black, Color.Green]),
        ("Hallowed Fountain", [Color.White, Color.Blue]),
        ("City of Brass", [minBound .. maxBound]),
        ("Evolving Wilds", []),
        -- One ability costs white and black mana, and makes none.
        ("Vault of the Archangel", []),
        -- Its coloured mana is for creature spells of one type alone.
        ("Unclaimed Territory", []),
        ("Llanowar Elves", [])
      ]
