{-# LANGUAGE Safe #-}

module Parun.Codec.ModeMemorySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ModeMemory as ModeMemory
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ModeMemory as ModeMemory

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ModeMemory" $ do
  Spec.it s "ObjectLifetime" $
    CommonSpec.assertCodec
      s
      ModeMemory.codec
      ModeMemory.ObjectLifetime
      " \"ObjectLifetime\" "
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      ModeMemory.codec
      ModeMemory.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ModeMemory.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ModeMemory.codec
