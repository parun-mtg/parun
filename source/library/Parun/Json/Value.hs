{-# LANGUAGE Safe #-}

module Parun.Json.Value where

import qualified Control.Monad as Monad
import qualified Data.ByteString.Builder as Builder
import qualified Data.Text as Text
import qualified Parun.Decimal as Decimal
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Boolean as Boolean
import qualified Parun.Json.Null as Null
import qualified Parun.Json.Number as Number
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Zepto as Zepto

data Value
  = Null Null.Null
  | Boolean Boolean.Boolean
  | Number Number.Number
  | String String.String
  | Array (Array.Array Value)
  | Object (Object.Object Value)
  deriving (Eq, Ord, Show)

null :: Value
null = Null $ Null.MkNull ()

boolean :: Bool -> Value
boolean = Boolean . Boolean.MkBoolean

number :: Integer -> Integer -> Value
number m = Number . Number.MkNumber . Decimal.mkDecimal m

integer :: Integer -> Value
integer = flip number 0

text :: Text.Text -> Value
text = String . String.MkString

string :: Prelude.String -> Value
string = text . Text.pack

array :: [Value] -> Value
array = Array . Array.MkArray

pair :: String -> a -> Pair.Pair a
pair = Pair.MkPair . String.MkString . Text.pack

object :: [Pair.Pair Value] -> Value
object = Object . Object.MkObject

decode :: Zepto.Parser Value
decode = Array.decodeBlanks *> decodeBare <* Array.decodeBlanks

-- | A value with no blanks around it, picked by its first character.
decodeBare :: Zepto.Parser Value
decodeBare = do
  c <- Zepto.peekChar
  case c of
    Nothing -> Number <$> Number.decode
    Just 'n' -> Null <$> Null.decode
    Just 'f' -> Boolean <$> Boolean.decode
    Just 't' -> Boolean <$> Boolean.decode
    Just '"' -> String <$> String.decode
    Just '[' -> Array <$> Array.decode decode
    Just '{' -> Object <$> Object.decode decode
    Just _ -> Number <$> Number.decode

-- | Passes over a value with no blanks before it, building nothing: far cheaper
-- than 'decode', and it takes whatever 'decode' does. It checks only that
-- strings and brackets close, so it also takes some text that is no value.
skip :: Zepto.Parser ()
skip = do
  c <- Zepto.peekChar
  case c of
    Just '"' -> Zepto.anyChar *> skipString
    Just '[' -> Zepto.anyChar *> skipNested 1
    Just '{' -> Zepto.anyChar *> skipNested 1
    _ -> Monad.void decodeBare

-- | The rest of a string, its opening quote read.
skipString :: Zepto.Parser ()
skipString = do
  c <- Zepto.takeWhile (\x -> x /= '"' && x /= '\\') *> Zepto.anyChar
  Monad.when (c == '\\') (Zepto.anyChar *> skipString)

-- | The rest of an array or object, up to where this many brackets close.
skipNested :: Int -> Zepto.Parser ()
skipNested depth = do
  c <- Zepto.takeWhile (\x -> x /= '"' && x /= '[' && x /= ']' && x /= '{' && x /= '}') *> Zepto.anyChar
  case c of
    '"' -> skipString *> skipNested depth
    _
      | c == '[' || c == '{' -> skipNested (depth + 1)
      | depth > 1 -> skipNested (depth - 1)
      | otherwise -> pure ()

encode :: Value -> Builder.Builder
encode v = case v of
  Null n -> Null.encode n
  Boolean b -> Boolean.encode b
  Number n -> Number.encode n
  String s -> String.encode s
  Array a -> Array.encode encode a
  Object o -> Object.encode encode o
