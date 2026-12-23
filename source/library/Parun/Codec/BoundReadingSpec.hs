{-# LANGUAGE Safe #-}

module Parun.Codec.BoundReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BoundReading as BoundReading
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BoundReading as BoundReading

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BoundReading" $ do
  Spec.it s "BeforeMove" $
    CommonSpec.assertCodec
      s
      BoundReading.codec
      BoundReading.BeforeMove
      " \"BeforeMove\" "
  -- Parun.Codec.DamageKindSpec's reason.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s BoundReading.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BoundReading.codec
