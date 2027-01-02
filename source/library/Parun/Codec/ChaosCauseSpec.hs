{-# LANGUAGE Safe #-}

module Parun.Codec.ChaosCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChaosCause as ChaosCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChaosCause" $ do
  Spec.it s "PlanarDie" $
    CommonSpec.assertCodec s ChaosCause.codec ChaosCause.PlanarDie " {\"type\":\"PlanarDie\"} "
  Spec.it s "Instruction" $
    CommonSpec.assertCodec s ChaosCause.codec (ChaosCause.Instruction Nothing) " {\"type\":\"Instruction\"} "
  Spec.it s "Instruction for an object" $
    CommonSpec.assertCodec s ChaosCause.codec (ChaosCause.Instruction (Just (ObjectId.MkObjectId 7))) " {\"type\":\"Instruction\",\"value\":7} "
