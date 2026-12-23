{-# LANGUAGE Safe #-}

module Parun.Codec.InstanceOrdinalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InstanceOrdinal as InstanceOrdinal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.InstanceOrdinal as InstanceOrdinal

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InstanceOrdinal" $ do
  Spec.it s "the first instance" $
    CommonSpec.assertCodec s InstanceOrdinal.codec (InstanceOrdinal.MkInstanceOrdinal 0) " 0 "
  -- CR 702.136b's second instance of riot, which is the whole reason the ordinal
  -- exists.
  Spec.it s "the second instance" $
    CommonSpec.assertCodec s InstanceOrdinal.codec (InstanceOrdinal.MkInstanceOrdinal 1) " 1 "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s InstanceOrdinal.codec
