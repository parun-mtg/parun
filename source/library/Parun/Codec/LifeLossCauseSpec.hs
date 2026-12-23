{-# LANGUAGE Safe #-}

module Parun.Codec.LifeLossCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeLossCause as LifeLossCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LifeLossCause as LifeLossCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeLossCause" $ do
  -- CR 120.4c.
  Spec.it s "ByDamage" $
    CommonSpec.assertCodec s LifeLossCause.codec LifeLossCause.ByDamage " \"ByDamage\" "
  -- CR 119.3.
  Spec.it s "ByEffect" $
    CommonSpec.assertCodec s LifeLossCause.codec LifeLossCause.ByEffect " \"ByEffect\" "
  -- CR 119.4: a cost paid in life.
  Spec.it s "ByPayment" $
    CommonSpec.assertCodec s LifeLossCause.codec LifeLossCause.ByPayment " \"ByPayment\" "
  -- CR 729.1a: rule 729.1's own ability.
  Spec.it s "ByRadiation" $
    CommonSpec.assertCodec s LifeLossCause.codec LifeLossCause.ByRadiation " \"ByRadiation\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeLossCause.codec
