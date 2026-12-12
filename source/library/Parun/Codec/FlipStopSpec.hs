{-# LANGUAGE Safe #-}

module Parun.Codec.FlipStopSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.FlipStop as FlipStop
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.FlipStop as FlipStop

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FlipStop" $ do
  Spec.it s "AtLoss" $
    Common.assertCodec s FlipStop.codec FlipStop.AtLoss " \"AtLoss\" "
  Spec.it s "AtLossOrChoice" $
    Common.assertCodec s FlipStop.codec FlipStop.AtLossOrChoice " \"AtLossOrChoice\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s FlipStop.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s FlipStop.codec
