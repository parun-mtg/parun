{-# LANGUAGE Safe #-}

module Parun.Codec.PendingOriginSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PendingOrigin as PendingOrigin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PendingOrigin as PendingOrigin

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PendingOrigin" $ do
  Spec.it s "AsTransforms" $
    CommonSpec.assertCodec s PendingOrigin.codec PendingOrigin.AsTransforms " \"AsTransforms\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PendingOrigin.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PendingOrigin.codec
