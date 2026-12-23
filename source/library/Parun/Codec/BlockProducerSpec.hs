{-# LANGUAGE Safe #-}

module Parun.Codec.BlockProducerSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockProducer as BlockProducer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockProducer" $ do
  Spec.it s "Declared" $
    CommonSpec.assertCodec s BlockProducer.codec BlockProducer.Declared " {\"type\":\"Declared\"} "
  Spec.it s "PutOntoBattlefield" $
    CommonSpec.assertCodec s BlockProducer.codec BlockProducer.PutOntoBattlefield " {\"type\":\"PutOntoBattlefield\"} "
  Spec.it s "ByEffect" $
    CommonSpec.assertCodec
      s
      BlockProducer.codec
      (BlockProducer.ByEffect (Set.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 4]))
      " {\"type\":\"ByEffect\",\"value\":[3,4]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockProducer.codec
