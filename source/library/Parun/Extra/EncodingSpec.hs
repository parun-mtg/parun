{-# LANGUAGE Safe #-}

module Parun.Extra.EncodingSpec where

import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Encoding" $ do
  Spec.describe s "decodeUtf8" $ do
    Spec.it s "decodes a multi-byte character" $ do
      Spec.assertEq s (Encoding.Extra.decodeUtf8 (ByteString.pack [0x61, 0xc3, 0xa1])) (Right (Text.pack "a\xe1"))

    Spec.it s "says that invalid bytes are not UTF-8" $ do
      Spec.assertEq s (Bifunctor.first (Text.isPrefixOf (Text.pack "not valid UTF-8: ")) (Encoding.Extra.decodeUtf8 (ByteString.pack [0x61, 0xff]))) (Left True)

  Spec.describe s "decodeUtf8Lenient" $ do
    Spec.it s "decodes a multi-byte character" $ do
      Spec.assertEq s (Encoding.Extra.decodeUtf8Lenient (ByteString.pack [0x61, 0xc3, 0xa1])) (Text.pack "a\xe1")

    Spec.it s "replaces an invalid byte" $ do
      Spec.assertEq s (Encoding.Extra.decodeUtf8Lenient (ByteString.pack [0x61, 0xff, 0x62])) (Text.pack "a\xfffd\&b")
