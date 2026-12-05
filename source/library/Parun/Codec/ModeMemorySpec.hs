{-# LANGUAGE Safe #-}

module Parun.Codec.ModeMemorySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ModeMemory as ModeMemory
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ModeMemory as ModeMemory

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ModeMemory" $ do
  Spec.it s "ObjectLifetime" $
    Common.assertCodec
      s
      ModeMemory.codec
      ModeMemory.ObjectLifetime
      " \"ObjectLifetime\" "
  Spec.it s "ThisTurn" $
    Common.assertCodec
      s
      ModeMemory.codec
      ModeMemory.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s ModeMemory.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s ModeMemory.codec
