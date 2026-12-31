{-# LANGUAGE Safe #-}

module Parun.Codec.PaidCopiesSpec where

import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PaidCopies as PaidCopies
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PaidCopies as PaidCopies.Type

spec :: (Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PaidCopies" $ do
  let two = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []
  Spec.it s "the printed keyword" $
    CommonSpec.assertCodec s (PaidCopies.codec Keyword.codec) (PaidCopies.Type.MkPaidCopies two False) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}} "
  Spec.it s "tokens that aren't legendary" $
    CommonSpec.assertCodec s (PaidCopies.codec Keyword.codec) (PaidCopies.Type.MkPaidCopies two True) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"nonlegendary\":true} "
