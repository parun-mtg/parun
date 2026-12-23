{-# LANGUAGE Safe #-}

module Parun.Codec.BlockRoleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockRole as BlockRole
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockRole as BlockRole

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockRole" $ do
  Spec.it s "Blocker" $
    CommonSpec.assertCodec
      s
      BlockRole.codec
      BlockRole.Blocker
      " \"Blocker\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s BlockRole.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockRole.codec
