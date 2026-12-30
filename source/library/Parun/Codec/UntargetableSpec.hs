{-# LANGUAGE Safe #-}

module Parun.Codec.UntargetableSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Untargetable as Untargetable
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Untargetable as Untargetable

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Untargetable" $ do
  -- Autumn Willow's.
  Spec.it s "Shroud" $
    CommonSpec.assertCodec
      s
      Untargetable.codec
      Untargetable.Shroud
      " \"Shroud\" "
