{-# LANGUAGE Safe #-}

module Parun.Codec.NumberGuessSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NumberGuess as NumberGuess
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NumberGuess" $ do
  -- The Toymaker's Trap's "a number between 1 and 5".
  Spec.it s "MkNumberGuess" $
    CommonSpec.assertCodec
      s
      NumberGuess.codec
      (NumberGuess.MkNumberGuess 1 5 (SlotName.MkSlotName (Text.pack "guessed")))
      " {\"least\":1,\"most\":5,\"slot\":\"guessed\"} "
  Spec.it s "refuses an empty range" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"least\":6,\"most\":5,\"slot\":\"guessed\"} ") >>= Codec.decode NumberGuess.codec))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s NumberGuess.codec
