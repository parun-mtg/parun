{-# LANGUAGE Safe #-}

-- | Records packed into one file, each its key and its contents, each of those
-- followed by a NUL, so that none is decoded before it is read: how the web
-- client ships its data (script/bundle-data.js).
module Parun.Registry.Bundle where

import qualified Data.ByteString as ByteString
import qualified Data.Either as Either
import qualified Data.Map.Lazy as Map
import qualified Data.Text as Text
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common

-- | A bundle's records in order. A trailing key with no contents is dropped.
records :: ByteString.ByteString -> [(Text.Text, ByteString.ByteString)]
records =
  let pairs fields = case fields of
        key : contents : rest -> (Encoding.Extra.decodeUtf8Lenient key, contents) : pairs rest
        _ -> []
   in pairs . ByteString.split 0

-- | A bundle's records by key, each decoded from JSON when first read, or why
-- it does not decode.
table :: Codec.Codec a -> ByteString.ByteString -> Map.Map Text.Text (Either Text.Text a)
table codec = Map.map (\contents -> Encoding.Extra.decodeUtf8 contents >>= Common.parse >>= Codec.decode codec) . Map.fromList . records

-- | A table as a bundle holds it, 'table''s inverse: JSON escapes a NUL, so no
-- record's contents hold one.
render :: Codec.Codec a -> Map.Map Text.Text a -> Text.Text
render codec = Map.foldMapWithKey (\key a -> foldMap (\field -> Text.snoc field '\0') [key, Common.render (Codec.encode codec a)])

-- | A table of maps, one that does not decode holding nothing: the data they
-- are packed from decodes, which the tests that read it whole show.
orEmpty :: (Monoid a) => Map.Map Text.Text (Either Text.Text a) -> Map.Map Text.Text a
orEmpty = Map.map (Either.fromRight mempty)
