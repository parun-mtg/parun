{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DiscardCause as DiscardCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DiscardCause as DiscardCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DiscardCause" $ do
  Spec.it s "Ordinary" $
    CommonSpec.assertCodec
      s
      DiscardCause.codec
      DiscardCause.Ordinary
      " \"Ordinary\" "
  Spec.it s "ByEffect" $
    CommonSpec.assertCodec
      s
      DiscardCause.codec
      DiscardCause.ByEffect
      " \"ByEffect\" "
  Spec.it s "ToPayCyclingCost" $
    CommonSpec.assertCodec
      s
      DiscardCause.codec
      DiscardCause.ToPayCyclingCost
      " \"ToPayCyclingCost\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DiscardCause.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s DiscardCause.codec
