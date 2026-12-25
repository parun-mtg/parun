{-# LANGUAGE Safe #-}

module Parun.Codec.TriggeringMoveSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggeringMove as TriggeringMove
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TriggeringMove as TriggeringMove

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggeringMove" $ do
  Spec.it s "Entering" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.Entering
      " \"Entering\" "
  Spec.it s "Dying" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.Dying
      " \"Dying\" "
  Spec.it s "Leaving" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.Leaving
      " \"Leaving\" "
  Spec.it s "Attacking" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.Attacking
      " \"Attacking\" "
  Spec.it s "GainingLife" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.GainingLife
      " \"GainingLife\" "
  Spec.it s "CastingOrCopying" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.CastingOrCopying
      " \"CastingOrCopying\" "
  Spec.it s "Drawing" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.Drawing
      " \"Drawing\" "
  Spec.it s "TurningFaceUp" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.TurningFaceUp
      " \"TurningFaceUp\" "
  Spec.it s "DealingCombatDamageToPlayer" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.DealingCombatDamageToPlayer
      " \"DealingCombatDamageToPlayer\" "
  Spec.it s "BeingDealtDamage" $
    CommonSpec.assertCodec
      s
      TriggeringMove.codec
      TriggeringMove.BeingDealtDamage
      " \"BeingDealtDamage\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TriggeringMove.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TriggeringMove.codec
