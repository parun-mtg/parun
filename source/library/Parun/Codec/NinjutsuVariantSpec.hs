{-# LANGUAGE Safe #-}

module Parun.Codec.NinjutsuVariantSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NinjutsuVariant as NinjutsuVariant
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NinjutsuVariant as NinjutsuVariant

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NinjutsuVariant" $ do
  Spec.it s "Commander" $
    CommonSpec.assertCodec
      s
      NinjutsuVariant.codec
      NinjutsuVariant.Commander
      " \"Commander\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s NinjutsuVariant.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s NinjutsuVariant.codec
