{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityAct as AbilityAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityAct as AbilityAct

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityAct" $ do
  Spec.it s "Activated" $
    CommonSpec.assertCodec
      s
      AbilityAct.codec
      AbilityAct.Activated
      " \"Activated\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AbilityAct.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AbilityAct.codec
