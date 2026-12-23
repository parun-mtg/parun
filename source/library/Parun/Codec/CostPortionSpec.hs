{-# LANGUAGE Safe #-}

module Parun.Codec.CostPortionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostPortion as CostPortion
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostPortion as CostPortion

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostPortion" $ do
  Spec.it s "TotalCost" $
    CommonSpec.assertCodec s CostPortion.codec CostPortion.TotalCost " \"TotalCost\" "
  Spec.it s "OnX" $
    CommonSpec.assertCodec s CostPortion.codec CostPortion.OnX " \"OnX\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CostPortion.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CostPortion.codec
