{-# LANGUAGE Safe #-}

module Parun.Json.PrettySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Extra.Builder as Builder
import qualified Parun.Json.Pretty as Pretty
import qualified Parun.Json.Value as Value
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Json.Pretty" $ do
  Spec.describe s "encode" $ do
    let encode = Builder.toString . Pretty.encode

    Spec.it s "ends a scalar with a newline" $ do
      Spec.assertEq s (encode (Value.string "a\n\"b\"")) "\"a\\n\\\"b\\\"\"\n"

    Spec.it s "keeps an empty array and an empty object closed" $ do
      Spec.assertEq s (fmap encode [Value.array [], Value.object []]) ["[]\n", "{}\n"]

    Spec.it s "indents by two spaces and sorts keys at every level, not elements" $ do
      let value =
            Value.object
              [ Value.pair "b" (Value.array [Value.integer 2, Value.integer 1, Value.array []]),
                Value.pair "a" (Value.object [Value.pair "d" Value.null, Value.pair "C" (Value.boolean True)])
              ]
      Spec.assertEq
        s
        (lines (encode value))
        [ "{",
          "  \"a\": {",
          "    \"C\": true,",
          "    \"d\": null",
          "  },",
          "  \"b\": [",
          "    2,",
          "    1,",
          "    []",
          "  ]",
          "}"
        ]
