{-# LANGUAGE Safe #-}

module Parun.Codec.NumberFloorSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NumberFloor as NumberFloor
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NumberFloor as NumberFloor.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NumberFloor" $ do
  Spec.it s "HighBid" $
    CommonSpec.assertCodec s NumberFloor.codec NumberFloor.Type.HighBid " \"HighBid\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s NumberFloor.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s NumberFloor.codec
