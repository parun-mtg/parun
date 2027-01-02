{-# LANGUAGE Safe #-}

module Parun.Codec.RollCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollCause as RollCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RollCause as RollCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollCause" $ do
  Spec.it s "Resolving" $
    CommonSpec.assertCodec
      s
      RollCause.codec
      (RollCause.Resolving (ObjectId.MkObjectId 7))
      " {\"type\":\"Resolving\",\"value\":7} "
  Spec.it s "Visiting" $
    CommonSpec.assertCodec
      s
      RollCause.codec
      RollCause.Visiting
      " {\"type\":\"Visiting\"} "
