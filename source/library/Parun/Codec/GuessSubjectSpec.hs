{-# LANGUAGE Safe #-}

module Parun.Codec.GuessSubjectSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GuessSubject as GuessSubject
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GuessSubject" $ do
  Spec.it s "Cards" $
    Common.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.Cards (CardGuess.MkCardGuess (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))) GuessOver.AnyCard (SlotName.MkSlotName (Text.pack "chosen")) (Filter.And [])))
      " {\"type\":\"Cards\",\"value\":{\"cards\":{\"type\":\"InSlot\",\"value\":\"card\"},\"over\":\"AnyCard\",\"slot\":\"chosen\",\"proposition\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "SecretNumber" $
    Common.assertCodec
      s
      GuessSubject.codec
      (GuessSubject.SecretNumber (NumberGuess.MkNumberGuess 1 5 (SlotName.MkSlotName (Text.pack "guessed"))))
      " {\"type\":\"SecretNumber\",\"value\":{\"least\":1,\"most\":5,\"slot\":\"guessed\"}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s GuessSubject.codec
