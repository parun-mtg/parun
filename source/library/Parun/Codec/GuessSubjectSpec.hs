{-# LANGUAGE Safe #-}

module Parun.Codec.GuessSubjectSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GuessSubject as GuessSubject
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CharacteristicGuess as CharacteristicGuess
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GuessSubject" $ do
  Spec.it s "Cards" $
    CommonSpec.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.Cards (CardGuess.MkCardGuess (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))) GuessOver.AnyCard (SlotName.MkSlotName (Text.pack "chosen")) (Filter.And [])))
      " {\"type\":\"Cards\",\"value\":{\"cards\":{\"type\":\"InSlot\",\"value\":\"card\"},\"over\":\"AnyCard\",\"slot\":\"chosen\",\"proposition\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "SecretNumber" $
    CommonSpec.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.SecretNumber (NumberGuess.MkNumberGuess 1 5 (SlotName.MkSlotName (Text.pack "guessed"))))
      " {\"type\":\"SecretNumber\",\"value\":{\"least\":1,\"most\":5,\"slot\":\"guessed\"}} "
  Spec.it s "Permanent" $
    CommonSpec.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.Permanent (Filter.And []) (SlotName.MkSlotName (Text.pack "culprit")) (SlotName.MkSlotName (Text.pack "guess")))
      " {\"type\":\"Permanent\",\"value\":{\"among\":{\"type\":\"And\",\"value\":[]},\"secret\":\"culprit\",\"slot\":\"guess\"}} "
  Spec.it s "Names" $
    CommonSpec.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.Names (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "pile"))))
      " {\"type\":\"Names\",\"value\":{\"type\":\"InSlot\",\"value\":\"pile\"}} "
  Spec.it s "Artist" $
    CommonSpec.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.Artist (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))))
      " {\"type\":\"Artist\",\"value\":{\"type\":\"InSlot\",\"value\":\"card\"}} "
  Spec.it s "Characteristic" $
    CommonSpec.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.Characteristic (CharacteristicGuess.MkCharacteristicGuess (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))) (Map.singleton (Text.pack "mana value") Measure.ManaValue)))
      " {\"type\":\"Characteristic\",\"value\":{\"card\":{\"type\":\"InSlot\",\"value\":\"card\"},\"categories\":{\"mana value\":\"ManaValue\"}}} "
