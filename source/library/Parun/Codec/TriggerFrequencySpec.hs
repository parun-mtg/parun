{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerFrequencySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggerFrequency" $ do
  Spec.it s "EveryTime" $
    CommonSpec.assertCodec
      s
      TriggerFrequency.codec
      TriggerFrequency.EveryTime
      " \"EveryTime\" "
  Spec.it s "FirstTimeEachTurn" $
    CommonSpec.assertCodec
      s
      TriggerFrequency.codec
      TriggerFrequency.FirstTimeEachTurn
      " \"FirstTimeEachTurn\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TriggerFrequency.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TriggerFrequency.codec
