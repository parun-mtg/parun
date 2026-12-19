{-# LANGUAGE Safe #-}

module Parun.Codec.LethalDamageSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LethalDamage as LethalDamage
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.LethalDamage as LethalDamage

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LethalDamage" $ do
  Spec.it s "MeasuredByPower" $
    Common.assertCodec
      s
      LethalDamage.codec
      LethalDamage.MeasuredByPower
      " \"MeasuredByPower\" "
  Spec.it s "DealtByOneSource" $
    Common.assertCodec
      s
      LethalDamage.codec
      LethalDamage.DealtByOneSource
      " \"DealtByOneSource\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s LethalDamage.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s LethalDamage.codec
