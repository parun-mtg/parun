{-# LANGUAGE Safe #-}

module Parun.Codec.UntargetableSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Untargetable as Untargetable
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Untargetable as Untargetable

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Untargetable" $ do
  -- Autumn Willow's.
  Spec.it s "Shroud" $
    Common.assertCodec
      s
      Untargetable.codec
      Untargetable.Shroud
      " \"Shroud\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s Untargetable.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s Untargetable.codec
