{-# LANGUAGE Safe #-}

module Parun.Codec.GuessSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Guess as Guess
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Guess" $ do
  -- The Toymaker's Trap's "an opponent guesses which number you chose".
  Spec.it s "MkGuess" $
    CommonSpec.assertCodec
      s
      Guess.codec
      Guess.MkGuess
        { Guess.subject = GuessSubject.SecretNumber (NumberGuess.MkNumberGuess 1 5 (SlotName.MkSlotName (Text.pack "guessed"))),
          Guess.guesser = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "guesser")),
          Guess.right = SlotName.MkSlotName (Text.pack "right")
        }
      " {\"subject\":{\"type\":\"SecretNumber\",\"value\":{\"least\":1,\"most\":5,\"slot\":\"guessed\"}},\"guesser\":{\"type\":\"InSlot\",\"value\":\"guesser\"},\"right\":\"right\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Guess.codec
