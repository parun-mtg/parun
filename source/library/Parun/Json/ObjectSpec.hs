{-# LANGUAGE Safe #-}

module Parun.Json.ObjectSpec where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.ByteString.Builder as Builder
import qualified Data.Char as Char
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Builder as Builder
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Spec as Spec
import qualified Parun.Zepto as Zepto

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Json.Object" $ do
  let object :: [(String, a)] -> Object.Object a
      object = Object.MkObject . fmap (\(n, v) -> Pair.MkPair (String.MkString $ Text.pack n) v)

  Spec.describe s "decode" $ do
    let p :: Zepto.Parser Prelude.String
        p = Applicative.some $ Zepto.satisfy Char.isDigit

    Spec.it s "succeeds with an empty object" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{}")) . Just $ object []

    Spec.it s "succeeds with an empty object with blank space" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{ }")) . Just $ object []

    Spec.it s "succeeds with a single pair" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{\"a\":1}")) . Just $ object [("a", "1")]

    Spec.it s "succeeds with a single pair with blank space" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{ \"a\":1 }")) . Just $ object [("a", "1")]

    Spec.it s "succeeds with multiple pairs" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{\"a\":1,\"b\":2}")) . Just $ object [("a", "1"), ("b", "2")]

    Spec.it s "succeeds with multiple pairs with blank space" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{ \"a\":1 , \"b\":2 }")) . Just $ object [("a", "1"), ("b", "2")]

    Spec.it s "fails with leading comma" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{,\"a\":1}")) Nothing

    Spec.it s "fails with trailing comma" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{\"a\":1,}")) Nothing

    Spec.it s "fails with extra comma" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{\"a\":1,,\"b\":2}")) Nothing

    Spec.it s "fails with only comma" $ do
      Spec.assertEq s (Zepto.parseMaybe (Object.decode p) (Text.pack "{,}")) Nothing

  Spec.describe s "decodeKeyed" $ do
    let digits = Applicative.some $ Zepto.satisfy Char.isDigit
        skip = Monad.void (Zepto.takeWhile Char.isAlpha)
        p = Object.decodeKeyed skip (\key -> if key == Text.pack "b" then Just digits else Nothing)

    Spec.it s "keeps only the members their key picks a parser for" $ do
      Spec.assertEq s (Zepto.parseMaybe p (Text.pack "{ \"a\" : x , \"b\" : 2 , \"c\":y }")) . Just $ object [("b", "2")]

    Spec.it s "succeeds with every member passed over" $ do
      Spec.assertEq s (Zepto.parseMaybe p (Text.pack "{\"a\":x}")) . Just $ object []

    Spec.it s "fails when a picked member's parser does" $ do
      Spec.assertEq s (Zepto.parseMaybe p (Text.pack "{\"b\":x}")) Nothing

  Spec.describe s "encode" $ do
    let b = Builder.integerDec

    Spec.it s "encodes empty object" $ do
      Spec.assertEq s (Builder.toString . Object.encode b $ object []) "{}"

    Spec.it s "encodes single pair" $ do
      Spec.assertEq s (Builder.toString . Object.encode b $ object [("a", 1)]) "{\"a\":1}"

    Spec.it s "encodes multiple pairs" $ do
      Spec.assertEq s (Builder.toString . Object.encode b $ object [("a", 1), ("b", 2)]) "{\"a\":1,\"b\":2}"
