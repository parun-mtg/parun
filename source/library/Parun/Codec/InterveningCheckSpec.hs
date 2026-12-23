{-# LANGUAGE Safe #-}

module Parun.Codec.InterveningCheckSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InterveningCheck as InterveningCheck
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.InterveningCheck as InterveningCheck

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InterveningCheck" $ do
  Spec.it s "OnTriggerAndResolution" $
    CommonSpec.assertCodec
      s
      InterveningCheck.codec
      InterveningCheck.OnTriggerAndResolution
      " \"OnTriggerAndResolution\" "
  Spec.it s "OnTriggerOnly" $
    CommonSpec.assertCodec
      s
      InterveningCheck.codec
      InterveningCheck.OnTriggerOnly
      " \"OnTriggerOnly\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s InterveningCheck.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s InterveningCheck.codec
