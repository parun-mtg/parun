{-# LANGUAGE Safe #-}

module Parun.Codec.ManaProducerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaProducer as ManaProducer
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaProducer as ManaProducer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaProducer" $ do
  Spec.it s "TappedForMana" $
    Common.assertCodec s ManaProducer.codec ManaProducer.TappedForMana " \"TappedForMana\" "
  Spec.it s "YourSpellOrAbility" $
    Common.assertCodec s ManaProducer.codec ManaProducer.YourSpellOrAbility " \"YourSpellOrAbility\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s ManaProducer.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s ManaProducer.codec
