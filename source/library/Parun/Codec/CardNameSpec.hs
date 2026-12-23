{-# LANGUAGE Safe #-}

module Parun.Codec.CardNameSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardName as CardName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardName" $ do
  Spec.it s "MkCardName" $
    CommonSpec.assertCodec
      s
      CardName.codec
      (CardName.MkCardName (Text.pack "a"))
      " \"a\" "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CardName.codec

  Spec.it s "rejects a non-string" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " 1 ") >>= Codec.decode CardName.codec))
      "expected a decode failure"
