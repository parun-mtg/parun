{-# LANGUAGE Safe #-}

module Parun.Extra.Encoding where

import qualified Data.ByteString as ByteString
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding

-- | The text the bytes encode as UTF-8, or why they encode none.
decodeUtf8 :: ByteString.ByteString -> Either Text.Text Text.Text
decodeUtf8 bytes = case Encoding.decodeUtf8' bytes of
  Left err -> Left (Text.pack ("not valid UTF-8: " <> show err))
  Right text -> Right text

-- | The text the bytes encode as UTF-8, with U+FFFD for whatever is invalid.
decodeUtf8Lenient :: ByteString.ByteString -> Text.Text
decodeUtf8Lenient = Encoding.decodeUtf8Lenient
