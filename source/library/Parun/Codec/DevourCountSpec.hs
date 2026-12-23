{-# LANGUAGE Safe #-}

module Parun.Codec.DevourCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DevourCount as DevourCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DevourCount as DevourCount

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DevourCount" $ do
  -- CR 702.82a: Thunder-Thrash Elder's devour 3.
  Spec.it s "Fixed carries its N" $
    CommonSpec.assertCodec s DevourCount.codec (DevourCount.Fixed 3) " {\"type\":\"Fixed\",\"value\":3} "
  -- CR 702.82b: Thromok the Insatiable's devour X.
  Spec.it s "Devoured carries none" $
    CommonSpec.assertCodec s DevourCount.codec DevourCount.Devoured " {\"type\":\"Devoured\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DevourCount.codec
