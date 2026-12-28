{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Parun.RatingSpec where

import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack
import qualified Parun.Play.Rating as Rating
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Rarity as Rarity

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Rating" $ do
  let rates :: Rarity.Rarity -> [(String, Integer)] -> m ()
      rates rarity = Foldable.traverse_ $ \(name, expected) -> do
        card <- S.cardOf s registry name
        Spec.assertEqWith s (name <> ", " <> show rarity) (Rating.rate rarity card) expected
      commons = rates Rarity.MkCommon

  Spec.it s "a rarer card is worth more"
    . Foldable.for_ [(Rarity.MkCommon, 0), (Rarity.MkUncommon, 1), (Rarity.MkRare, 2), (Rarity.MkMythic, 3), (Rarity.MkSpecial, 2)]
    $ \(rarity, expected) -> rates rarity [("Divination", expected), ("Grizzly Bears", 2 + expected)]

  Spec.it s "a creature is worth 2, and its body against its cost, a star counting as 1" $
    commons [("Grizzly Bears", 2), ("Savannah Lions", 3), ("Yargle, Glutton of Urborg", 4), ("Elvish Visionary", 0), ("Slag Fiend", 2), ("Phyrexian Dreadnought", 5), ("Prodigal Sorcerer", 0)]

  Spec.it s "a combat keyword is worth 1, up to 2" $
    commons [("Serra Angel", 1), ("Vampire Nighthawk", 3)]

  Spec.it s "a planeswalker is worth 3" $
    commons [("Jace Beleren", 3)]

  Spec.it s "a spell or Aura that can target a creature is worth 1" $ do
    commons [("Shock", 1), ("Pacifism", 1), ("Giant Growth", 1), ("Vindicate", 1), ("Hero's Downfall", 1), ("Fire", 1)]
    commons [("Divination", 0), ("Naturalize", 0), ("Raise Dead", 0), ("Oblivion Ring", 0)]

  Spec.it s "a card of mana value 6 or more is worth 1 less" $
    commons [("Craw Wurm", -1)]

  Spec.it s "a basic land is worth less than anything, and another land its rarity" $ do
    commons [("Island", -2), ("Jungle Hollow", 0)]
    rates Rarity.MkRare [("City of Brass", 2)]
