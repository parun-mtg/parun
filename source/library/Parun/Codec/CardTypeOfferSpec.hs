{-# LANGUAGE Safe #-}

module Parun.Codec.CardTypeOfferSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardTypeOffer as CardTypeOffer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardTypeOffer as CardTypeOffer.Type
import qualified Parun.Types.ExiledPile as ExiledPile

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardTypeOffer" $ do
  Spec.it s "Every" $ CommonSpec.assertCodec s CardTypeOffer.codec CardTypeOffer.Type.Every " {\"type\":\"Every\"} "
  Spec.it s "Listed" $
    CommonSpec.assertCodec
      s
      CardTypeOffer.codec
      (CardTypeOffer.Type.Listed (CardType.Artifact :| [CardType.Creature]))
      " {\"type\":\"Listed\",\"value\":[\"Artifact\",\"Creature\"]} "
  -- CR 702.167c: Apex Observatory's "a card type shared among two exiled cards
  -- used to craft it".
  Spec.it s "SharedIn" $
    CommonSpec.assertCodec
      s
      CardTypeOffer.codec
      (CardTypeOffer.Type.SharedIn 2 ExiledPile.CraftMaterials)
      " {\"type\":\"SharedIn\",\"value\":{\"count\":2,\"pile\":{\"type\":\"CraftMaterials\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CardTypeOffer.codec
