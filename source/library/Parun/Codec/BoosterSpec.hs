{-# LANGUAGE Safe #-}

module Parun.Codec.BoosterSpec where

import qualified Data.Bifunctor as Bifunctor
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Booster as Booster
import qualified Parun.Codec.Rarity as Rarity
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.BoosterLayout as BoosterLayout
import qualified Parun.Types.BoosterSheet as BoosterSheet
import qualified Parun.Types.Rarity as Rarity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Booster" $ do
  let keyed = Map.fromList . fmap (Bifunctor.first Text.pack)
  Spec.it s "a set's layouts, sheets and rarities" $
    CommonSpec.assertCodec
      s
      Booster.codec
      Booster.MkBooster
        { Booster.name = Text.pack "Tarkir: Dragonstorm",
          Booster.releaseDate = Text.pack "2025-04-11",
          Booster.layouts = BoosterLayout.MkBoosterLayout 252 (keyed [("common", 7), ("rare", 1)]) :| [],
          Booster.sheets = keyed [("common", BoosterSheet.MkBoosterSheet True (keyed [("TDM", keyed [("104", 1), ("107", 2)])]))],
          Booster.rarities = keyed [("SPG", keyed [("104", Rarity.MkMythic)])]
        }
      "{\"name\":\"Tarkir: Dragonstorm\",\"releaseDate\":\"2025-04-11\",\"layouts\":[{\"weight\":252,\"contents\":{\"common\":7,\"rare\":1}}],\"sheets\":{\"common\":{\"balanced\":true,\"cards\":{\"TDM\":{\"104\":1,\"107\":2}}}},\"rarities\":{\"SPG\":{\"104\":\"mythic\"}}}"

  Spec.it s "every rarity" $
    CommonSpec.assertEnumCodec s Rarity.codec
