{-# LANGUAGE Safe #-}

module Parun.Codec.ExtraPhaseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExtraPhase as ExtraPhase
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExtraPhase as ExtraPhase

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExtraPhase" $ do
  Spec.it s "ExtraBeginning" $
    CommonSpec.assertCodec
      s
      ExtraPhase.codec
      ExtraPhase.ExtraBeginning
      " \"ExtraBeginning\" "
  Spec.it s "ExtraUpkeep" $
    CommonSpec.assertCodec
      s
      ExtraPhase.codec
      ExtraPhase.ExtraUpkeep
      " \"ExtraUpkeep\" "
  Spec.it s "ExtraCombat" $
    CommonSpec.assertCodec
      s
      ExtraPhase.codec
      ExtraPhase.ExtraCombat
      " \"ExtraCombat\" "
  Spec.it s "ExtraMain" $
    CommonSpec.assertCodec
      s
      ExtraPhase.codec
      ExtraPhase.ExtraMain
      " \"ExtraMain\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ExtraPhase.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ExtraPhase.codec
