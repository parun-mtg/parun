{-# LANGUAGE Safe #-}

module Parun.Codec.SacrificerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Sacrificer as Sacrificer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Sacrificer as Sacrificer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Sacrificer" $ do
  Spec.it s "EffectController" $
    CommonSpec.assertCodec
      s
      Sacrificer.codec
      Sacrificer.EffectController
      " \"EffectController\" "
  Spec.it s "PermanentController" $
    CommonSpec.assertCodec
      s
      Sacrificer.codec
      Sacrificer.PermanentController
      " \"PermanentController\" "
  -- Exhaustive where the two literals above are representative: Arm.enum
  -- derives the arm list from the type.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Sacrificer.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Sacrificer.codec
