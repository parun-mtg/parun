{-# LANGUAGE Safe #-}

module Parun.Codec.TapCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TapCause as TapCause
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.TapCause as TapCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapCause" $ do
  Spec.it s "DeclaredAsAttacker" $
    Common.assertCodec
      s
      TapCause.codec
      TapCause.DeclaredAsAttacker
      " \"DeclaredAsAttacker\" "
  Spec.it s "OtherTap" $
    Common.assertCodec
      s
      TapCause.codec
      TapCause.OtherTap
      " \"OtherTap\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s TapCause.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s TapCause.codec
