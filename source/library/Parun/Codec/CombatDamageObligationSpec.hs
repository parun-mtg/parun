{-# LANGUAGE Safe #-}

module Parun.Codec.CombatDamageObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CombatDamageObligation as CombatDamageObligation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CombatDamageObligation" $ do
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec
      s
      CombatDamageObligation.codec
      CombatDamageObligation.Mandatory
      " \"Mandatory\" "
  Spec.it s "Optional" $
    CommonSpec.assertCodec
      s
      CombatDamageObligation.codec
      CombatDamageObligation.Optional
      " \"Optional\" "
