{-# LANGUAGE Safe #-}

module Parun.Extra.Builder where

import qualified Data.ByteString.Builder as Builder
import qualified Data.ByteString.Lazy as LazyByteString
import qualified Data.Text as Text
import qualified Parun.Extra.Encoding as Encoding

-- | Converts a builder into a string, assuming a UTF-8 encoding.
toString :: Builder.Builder -> String
toString = Text.unpack . toText

-- | 'toString', kept packed.
toText :: Builder.Builder -> Text.Text
toText = Encoding.decodeUtf8Lenient . LazyByteString.toStrict . Builder.toLazyByteString
