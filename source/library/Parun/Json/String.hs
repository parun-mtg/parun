{-# LANGUAGE Safe #-}

module Parun.Json.String where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.ByteString.Builder as Builder
import qualified Data.ByteString.Builder.Prim as Prim
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Word as Word
import qualified Parun.Extra.Ord as Ord
import qualified Parun.Extra.Semigroup as Semigroup
import qualified Parun.Zepto as Zepto

newtype String = MkString
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)

decode :: Zepto.Parser Parun.Json.String.String
decode = Zepto.char '"' *> decodeBody []

-- | The rest of a string, after the chunks read so far, newest first. A run of
-- unescaped characters is read in one step.
decodeBody :: [Text.Text] -> Zepto.Parser Parun.Json.String.String
decodeBody chunks = do
  chunk <- Zepto.takeWhile isUnescaped
  next <- Zepto.peekChar
  if next == Just '\\'
    then do
      c <- Zepto.anyChar *> decodeEscapedChar
      decodeBody (Text.singleton c : chunk : chunks)
    else Zepto.char '"' *> (pure $! MkString (assemble (chunk : chunks)))

-- | Joins the chunks, newest first. A lone chunk is a slice of the whole
-- input, so it is copied rather than keeping the input alive.
assemble :: [Text.Text] -> Text.Text
assemble chunks = case chunks of
  [chunk] -> Text.copy chunk
  _ -> Text.concat (reverse chunks)

isUnescaped :: Char -> Bool
isUnescaped c = c >= ' ' && c /= '"' && c /= '\\'

decodeEscapedChar :: Zepto.Parser Char
decodeEscapedChar =
  Applicative.asum
    [ '"' <$ Zepto.char '"',
      '\\' <$ Zepto.char '\\',
      '/' <$ Zepto.char '/',
      '\b' <$ Zepto.char 'b',
      '\f' <$ Zepto.char 'f',
      '\n' <$ Zepto.char 'n',
      '\r' <$ Zepto.char 'r',
      '\t' <$ Zepto.char 't',
      Zepto.char 'u' *> decodeCodePoint
    ]

decodeCodePoint :: Zepto.Parser Char
decodeCodePoint = do
  hi <- decodeHex
  if Ord.between 0xd800 0xdbff hi
    then do
      lo <- Zepto.string (Text.pack "\\u") *> decodeHex
      Monad.unless (Ord.between 0xdc00 0xdfff lo) $ Zepto.failure "invalid low surrogate"
      pure . Char.chr $ 0x10000 + ((hi - 0xd800) * 0x400) + (lo - 0xdc00)
    else do
      Monad.when (Ord.between 0xdc00 0xdfff hi) $ Zepto.failure "unpaired low surrogate"
      pure $ Char.chr hi

decodeHex :: Zepto.Parser Int
decodeHex = do
  ds <- Monad.replicateM 4 $ Zepto.satisfy Char.isHexDigit
  pure $ Foldable.foldl' (\n d -> (16 * n) + Char.digitToInt d) 0 ds

encode :: Parun.Json.String.String -> Builder.Builder
encode =
  Semigroup.around (Builder.charUtf8 '"') (Builder.charUtf8 '"')
    . encodeBody
    . unwrap

-- | The characters between the quotes, byte by byte: past ASCII, every byte of a
-- character is 0x80 or more, and none of those needs an escape.
encodeBody :: Text.Text -> Builder.Builder
encodeBody =
  Encoding.encodeUtf8BuilderEscaped $
    Prim.condB (\w -> w >= 0x20 && w /= 0x22 && w /= 0x5c) (Prim.liftFixedToBounded Prim.word8) escape

-- | A byte needing an escape: a short one if JSON has it, else by code point.
escape :: Prim.BoundedPrim Word.Word8
escape =
  let short w c = Prim.condB (== w) (Prim.liftFixedToBounded (const ('\\', c) Prim.>$< (Prim.char7 Prim.>*< Prim.char7)))
      long = Prim.liftFixedToBounded ((\w -> (('\\', 'u'), (('0', '0'), w))) Prim.>$< ((Prim.char7 Prim.>*< Prim.char7) Prim.>*< (Prim.char7 Prim.>*< Prim.char7) Prim.>*< Prim.word8HexFixed))
   in short 0x22 '"' . short 0x5c '\\' . short 0x08 'b' . short 0x0c 'f' . short 0x0a 'n' . short 0x0d 'r' $ short 0x09 't' long
