{-# LANGUAGE Safe #-}

module Parun.Codec.OutsideOfferSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OutsideOffer as OutsideOffer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.OutsideOffer as OutsideOffer
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OutsideOffer" $ do
  Spec.it s "Owned" $
    CommonSpec.assertCodec
      s
      OutsideOffer.codec
      OutsideOffer.Owned
      " {\"type\":\"Owned\"} "
  Spec.it s "Sideboard" $
    CommonSpec.assertCodec
      s
      OutsideOffer.codec
      (OutsideOffer.Sideboard (PlayerRef.Relative PlayerRelation.You) Nothing)
      " {\"type\":\"Sideboard\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "Sideboard, revealed until a land card" $
    CommonSpec.assertCodec
      s
      OutsideOffer.codec
      (OutsideOffer.Sideboard (PlayerRef.Relative PlayerRelation.You) (Just (Filter.HasCardType CardType.Land)))
      " {\"type\":\"Sideboard\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"until\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
