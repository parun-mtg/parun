{-# LANGUAGE Safe #-}

module Parun.Codec.ManaScaleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaScale as ManaScale
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaScale as ManaScale

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaScale" $ do
  Spec.it s "Keeps" $
    CommonSpec.assertCodec s ManaScale.codec ManaScale.Keeps " {\"type\":\"Keeps\"} "
  Spec.it s "Exactly" $
    CommonSpec.assertCodec s ManaScale.codec (ManaScale.Exactly 1) " {\"type\":\"Exactly\",\"value\":1} "
  Spec.it s "Times" $
    CommonSpec.assertCodec s ManaScale.codec (ManaScale.Times 2) " {\"type\":\"Times\",\"value\":2} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ManaScale.codec
