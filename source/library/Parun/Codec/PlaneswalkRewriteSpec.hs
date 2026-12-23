{-# LANGUAGE Safe #-}

module Parun.Codec.PlaneswalkRewriteSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlaneswalkRewrite" $ do
  -- Susan Foreman.
  Spec.it s "ArrangeTopTwo" $
    CommonSpec.assertCodec s (PlaneswalkRewrite.codec Common.natural) PlaneswalkRewrite.ArrangeTopTwo " {\"type\":\"ArrangeTopTwo\"} "
  -- Fixed Point in Time, with a natural standing in for the effect.
  Spec.it s "RunEffects" $
    CommonSpec.assertCodec s (PlaneswalkRewrite.codec Common.natural) (PlaneswalkRewrite.RunEffects (Seq.fromList [7])) " {\"type\":\"RunEffects\",\"value\":[7]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (PlaneswalkRewrite.codec Common.natural)
