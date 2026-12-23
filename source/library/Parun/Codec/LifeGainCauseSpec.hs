{-# LANGUAGE Safe #-}

module Parun.Codec.LifeGainCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeGainCause as LifeGainCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LifeGainCause as LifeGainCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeGainCause" $ do
  -- CR 119.10.
  Spec.it s "AnyCause" $
    CommonSpec.assertCodec s LifeGainCause.codec LifeGainCause.AnyCause " \"AnyCause\" "
  -- CR 609.1: Rain of Gore.
  Spec.it s "ByOwnSpellOrAbility" $
    CommonSpec.assertCodec s LifeGainCause.codec LifeGainCause.ByOwnSpellOrAbility " \"ByOwnSpellOrAbility\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeGainCause.codec
