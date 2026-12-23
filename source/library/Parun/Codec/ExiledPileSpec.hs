{-# LANGUAGE Safe #-}

module Parun.Codec.ExiledPileSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ExiledPile as ExiledPile

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExiledPile" $ do
  Spec.it s "OwnAbilities" $
    CommonSpec.assertCodec s ExiledPile.codec ExiledPile.OwnAbilities " {\"type\":\"OwnAbilities\"} "
  Spec.it s "OfAbility" $
    CommonSpec.assertCodec s ExiledPile.codec (ExiledPile.OfAbility (AbilityName.MkAbilityName (Text.pack "warden"))) " {\"type\":\"OfAbility\",\"value\":\"warden\"} "
  Spec.it s "LastChosen" $
    CommonSpec.assertCodec s ExiledPile.codec ExiledPile.LastChosen " {\"type\":\"LastChosen\"} "
  Spec.it s "AsItEntered" $
    CommonSpec.assertCodec s ExiledPile.codec ExiledPile.AsItEntered " {\"type\":\"AsItEntered\"} "
  Spec.it s "CraftMaterials" $
    CommonSpec.assertCodec s ExiledPile.codec ExiledPile.CraftMaterials " {\"type\":\"CraftMaterials\"} "
  Spec.it s "OfCreator" $
    CommonSpec.assertCodec s ExiledPile.codec ExiledPile.OfCreator " {\"type\":\"OfCreator\"} "
  Spec.it s "WithCardsNamed" $
    CommonSpec.assertCodec s ExiledPile.codec (ExiledPile.WithCardsNamed (CardName.MkCardName (Text.pack "Arcane Savant"))) " {\"type\":\"WithCardsNamed\",\"value\":\"Arcane Savant\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ExiledPile.codec
