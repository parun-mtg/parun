{-# LANGUAGE Safe #-}

module Parun.Json.ValueSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Builder as Builder
import qualified Parun.Json.Value as Value
import qualified Parun.Spec as Spec
import qualified Parun.Zepto as Zepto

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Json.Value" $ do
  Spec.describe s "decode" $ do
    Spec.it s "parses null" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "null")) $ Just Value.null

    Spec.it s "parses a boolean" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "false")) . Just $ Value.boolean False

    Spec.it s "parses a number" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "0")) . Just $ Value.integer 0

    Spec.it s "parses a string" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "\"\"")) . Just $ Value.string ""

    Spec.it s "parses an array" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "[]")) . Just $ Value.array []

    Spec.it s "parses an object" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "{}")) . Just $ Value.object []

    Spec.it s "accepts leading blanks" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack " null")) $ Just Value.null

    Spec.it s "accepts trailing blanks" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "null ")) $ Just Value.null

    Spec.it s "accepts each kind of blank" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack " \t\n\rnull \t\n\r")) $ Just Value.null

    Spec.it s "fails with another blank" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "\fnull")) Nothing

    Spec.it s "fails with no input" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "")) Nothing

    Spec.it s "fails with an unknown token" $ do
      Spec.assertEq s (Zepto.parseMaybe Value.decode (Text.pack "x")) Nothing

  Spec.describe s "skip" $ do
    let rest = Zepto.parseMaybe (Value.skip *> Zepto.takeWhile (const True)) . Text.pack

    Spec.it s "passes over exactly the value 'decode' reads" $ do
      let values = ["null", "true", "-1.5e3", "\"\"", "\"a\\\"]}\\\\\"", "[]", "{}", "[1, [2, {\"a\": \"]\"}], 3]", "{\"a}\": {\"b\": [\"\\\"}\"]}, \"c\": 1}"]
      Spec.assertEq s (fmap (\x -> rest (x <> ", 1]")) values) (fmap (const (Just (Text.pack ", 1]"))) values)

    Spec.it s "fails with an unclosed string, array or object, or no value" $ do
      Spec.assertEq s (fmap rest ["\"a", "\"a\\\"", "[1, [2]", "{\"a\": \"}\"", "", "x"]) (replicate 6 Nothing)

  Spec.describe s "encode" $ do
    Spec.it s "encodes null" $ do
      Spec.assertEq s (Builder.toString $ Value.encode Value.null) "null"

    Spec.it s "encodes a boolean" $ do
      Spec.assertEq s (Builder.toString . Value.encode $ Value.boolean False) "false"

    Spec.it s "encodes a number" $ do
      Spec.assertEq s (Builder.toString . Value.encode $ Value.integer 0) "0"

    Spec.it s "encodes a string" $ do
      Spec.assertEq s (Builder.toString . Value.encode $ Value.string "") "\"\""

    Spec.it s "encodes an array" $ do
      Spec.assertEq s (Builder.toString . Value.encode $ Value.array []) "[]"

    Spec.it s "encodes an object" $ do
      Spec.assertEq s (Builder.toString . Value.encode $ Value.object []) "{}"
