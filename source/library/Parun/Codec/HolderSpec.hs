{-# LANGUAGE Safe #-}

module Parun.Codec.HolderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Holder as Holder
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Holder as Holder

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Holder" $ do
  Spec.it s "Owner" $
    CommonSpec.assertCodec
      s
      Holder.codec
      Holder.Owner
      " \"Owner\" "
