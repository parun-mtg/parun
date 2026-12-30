{-# LANGUAGE Safe #-}

module Parun.Codec.DistinctOfSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DistinctOf as DistinctOf
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DistinctOf as DistinctOf

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DistinctOf" $ do
  Spec.it s "BasicLandTypes" $
    CommonSpec.assertCodec
      s
      DistinctOf.codec
      DistinctOf.BasicLandTypes
      " \"BasicLandTypes\" "
