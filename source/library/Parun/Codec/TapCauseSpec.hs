{-# LANGUAGE Safe #-}

module Parun.Codec.TapCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TapCause as TapCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TapCause as TapCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapCause" $ do
  Spec.it s "DeclaredAsAttacker" $
    CommonSpec.assertCodec
      s
      TapCause.codec
      TapCause.DeclaredAsAttacker
      " \"DeclaredAsAttacker\" "
  Spec.it s "OtherTap" $
    CommonSpec.assertCodec
      s
      TapCause.codec
      TapCause.OtherTap
      " \"OtherTap\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TapCause.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TapCause.codec
