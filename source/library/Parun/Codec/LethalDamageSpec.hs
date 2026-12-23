{-# LANGUAGE Safe #-}

module Parun.Codec.LethalDamageSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LethalDamage as LethalDamage
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LethalDamage as LethalDamage

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LethalDamage" $ do
  Spec.it s "MeasuredByPower" $
    CommonSpec.assertCodec
      s
      LethalDamage.codec
      LethalDamage.MeasuredByPower
      " \"MeasuredByPower\" "
  Spec.it s "DealtByOneSource" $
    CommonSpec.assertCodec
      s
      LethalDamage.codec
      LethalDamage.DealtByOneSource
      " \"DealtByOneSource\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s LethalDamage.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s LethalDamage.codec
