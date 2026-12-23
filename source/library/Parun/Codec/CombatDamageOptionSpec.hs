{-# LANGUAGE Safe #-}

module Parun.Codec.CombatDamageOptionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CombatDamageOption as CombatDamageOption
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDamageOption as CombatDamageOption.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CombatDamageOption" $ do
  Spec.it s "AsThoughUnblocked" $
    CommonSpec.assertCodec s CombatDamageOption.codec CombatDamageOption.Type.AsThoughUnblocked " \"AsThoughUnblocked\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CombatDamageOption.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CombatDamageOption.codec
