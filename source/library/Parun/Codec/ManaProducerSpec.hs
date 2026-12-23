{-# LANGUAGE Safe #-}

module Parun.Codec.ManaProducerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaProducer as ManaProducer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaProducer as ManaProducer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaProducer" $ do
  Spec.it s "TappedForMana" $
    CommonSpec.assertCodec s ManaProducer.codec ManaProducer.TappedForMana " \"TappedForMana\" "
  Spec.it s "SpellOrAbility" $
    CommonSpec.assertCodec s ManaProducer.codec ManaProducer.SpellOrAbility " \"SpellOrAbility\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ManaProducer.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaProducer.codec
