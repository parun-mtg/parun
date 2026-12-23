{-# LANGUAGE Safe #-}

module Parun.Codec.TotalPowerActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TotalPowerAct as TotalPowerAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TotalPowerAct as TotalPowerAct

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TotalPowerAct" $ do
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec s TotalPowerAct.codec TotalPowerAct.Sacrifice " \"Sacrifice\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TotalPowerAct.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TotalPowerAct.codec
