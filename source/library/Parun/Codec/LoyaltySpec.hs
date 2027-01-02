{-# LANGUAGE Safe #-}

module Parun.Codec.LoyaltySpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Loyalty as Loyalty
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Loyalty as Loyalty

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Loyalty" $ do
  Spec.it s "Literal" $
    CommonSpec.assertCodec
      s
      Loyalty.codec
      (Loyalty.Literal 3)
      " {\"type\":\"Literal\",\"value\":3} "

  Spec.it s "Variable" $
    CommonSpec.assertCodec
      s
      Loyalty.codec
      Loyalty.Variable
      " {\"type\":\"Variable\"} "
  -- B.O.B. (Bevy of Beebles)'s printed loyalty.
  Spec.it s "Star" $
    CommonSpec.assertCodec
      s
      Loyalty.codec
      Loyalty.Star
      " {\"type\":\"Star\"} "

  -- The Literal payload is Natural, so a negative number is a decode failure
  -- rather than a wrapped negative going through a partial fromInteger.
  Spec.it s "rejects a negative number" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"type\":\"Literal\",\"value\":-1} ") >>= Codec.decode Loyalty.codec))
      "expected a decode failure"
