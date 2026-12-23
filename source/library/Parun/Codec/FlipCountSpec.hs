{-# LANGUAGE Safe #-}

module Parun.Codec.FlipCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.FlipCount as FlipCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FlipCount" $ do
  Spec.it s "Coins" $
    CommonSpec.assertCodec s FlipCount.codec (FlipCount.Coins (Quantity.Literal 5)) " {\"type\":\"Coins\",\"value\":{\"type\":\"Literal\",\"value\":5}} "
  Spec.it s "UntilLoss" $
    CommonSpec.assertCodec s FlipCount.codec (FlipCount.UntilLoss FlipStop.AtLoss) " {\"type\":\"UntilLoss\"} "
  Spec.it s "UntilLoss AtLossOrChoice" $
    CommonSpec.assertCodec s FlipCount.codec (FlipCount.UntilLoss FlipStop.AtLossOrChoice) " {\"type\":\"UntilLoss\",\"value\":{\"type\":\"AtLossOrChoice\"}} "
  Spec.it s "UntilLoss AtLossOrCount" $
    CommonSpec.assertCodec s FlipCount.codec (FlipCount.UntilLoss (FlipStop.AtLossOrCount (Quantity.Literal 3))) " {\"type\":\"UntilLoss\",\"value\":{\"type\":\"AtLossOrCount\",\"value\":{\"type\":\"Literal\",\"value\":3}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s FlipCount.codec
