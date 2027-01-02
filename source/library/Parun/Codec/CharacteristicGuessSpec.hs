{-# LANGUAGE Safe #-}

module Parun.Codec.CharacteristicGuessSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CharacteristicGuess as CharacteristicGuess
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CharacteristicGuess as CharacteristicGuess
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CharacteristicGuess" $ do
  Spec.it s "MkCharacteristicGuess" $
    CommonSpec.assertCodec
      s
      CharacteristicGuess.codec
      (CharacteristicGuess.MkCharacteristicGuess (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))) (Map.singleton (Text.pack "power") Measure.Power))
      " {\"card\":{\"type\":\"InSlot\",\"value\":\"card\"},\"categories\":{\"power\":\"Power\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CharacteristicGuess.codec
