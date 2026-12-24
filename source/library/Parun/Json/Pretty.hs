{-# LANGUAGE Safe #-}

module Parun.Json.Pretty where

import qualified Data.ByteString.Builder as Builder
import qualified Data.List as List
import qualified Parun.Extra.Monoid as Monoid
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value

-- | A whole file in the canonical form script/format-json.sh keeps the corpus
-- in: `jq --sort-keys` output, with one trailing newline.
encode :: Value.Value -> Builder.Builder
encode value = encodeAt 0 value <> Builder.charUtf8 '\n'

-- | A value whose own line is indented this many levels.
encodeAt :: Int -> Value.Value -> Builder.Builder
encodeAt depth value = case value of
  Value.Array a -> block depth '[' ']' . fmap (encodeAt (depth + 1)) $ Array.unwrap a
  Value.Object o ->
    block depth '{' '}'
      . fmap (\p -> String.encode (Pair.name p) <> Builder.stringUtf8 ": " <> encodeAt (depth + 1) (Pair.value p))
      . List.sortOn (String.unwrap . Pair.name)
      $ Object.unwrap o
  _ -> Value.encode value

-- | The items between brackets, each on a line of its own a level deeper;
-- nothing between them when there are none.
block :: Int -> Char -> Char -> [Builder.Builder] -> Builder.Builder
block depth open close items =
  let line n = Builder.charUtf8 '\n' <> Builder.stringUtf8 (replicate (2 * n) ' ')
      inside = case items of
        [] -> mempty
        _ -> line (depth + 1) <> Monoid.sepBy (Builder.charUtf8 ',' <> line (depth + 1)) items <> line depth
   in Builder.charUtf8 open <> inside <> Builder.charUtf8 close
