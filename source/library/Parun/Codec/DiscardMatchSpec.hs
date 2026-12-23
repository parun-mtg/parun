{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardMatchSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DiscardMatch as DiscardMatch
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DiscardMatch as DiscardMatch

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DiscardMatch" $ do
  Spec.it s "Only" $
    CommonSpec.assertCodec
      s
      DiscardMatch.codec
      (DiscardMatch.Only DiscardCause.ByEffect)
      " {\"type\":\"Only\",\"value\":\"ByEffect\"} "
  Spec.it s "Except" $
    CommonSpec.assertCodec
      s
      DiscardMatch.codec
      (DiscardMatch.Except DiscardCause.ToPayCyclingCost)
      " {\"type\":\"Except\",\"value\":\"ToPayCyclingCost\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s DiscardMatch.codec
