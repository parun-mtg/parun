{-# LANGUAGE Safe #-}

module Parun.Codec.TargetSelectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TargetSelection as TargetSelection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TargetSelection as TargetSelection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TargetSelection" $ do
  Spec.it s "OfRandomController" $
    CommonSpec.assertCodec
      s
      TargetSelection.codec
      TargetSelection.OfRandomController
      " \"OfRandomController\" "
  Spec.it s "WithNumberAtRandom" $
    CommonSpec.assertCodec
      s
      TargetSelection.codec
      TargetSelection.WithNumberAtRandom
      " \"WithNumberAtRandom\" "
