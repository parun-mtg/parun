{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | The specs of 'Parun.JsonCodec.Common', and the assertions every codec's spec
-- shares.
module Parun.JsonCodec.CommonSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.JsonSchema.Schema as Schema
import qualified Parun.JsonSchema.Validate as Validate
import qualified Parun.Spec as Spec

-- Normalization --------------------------------------------------------------

-- | Recursively sorts every object's keys, so that two values differing only in
-- key order compare equal. Arrays are deliberately left alone: JSON arrays
-- /are/ ordered, and the codec relies on that. Duplicate keys are not merged;
-- 'List.sortOn' is stable and the extraction helpers take the first match, so
-- the two agree.
sortKeys :: Value.Value -> Value.Value
sortKeys value = case value of
  Value.Array a -> Value.Array . Array.MkArray . fmap sortKeys $ Array.unwrap a
  Value.Object o ->
    Value.Object
      . Object.MkObject
      . List.sortOn (String.unwrap . Pair.name)
      . fmap (\p -> Pair.MkPair (Pair.name p) (sortKeys (Pair.value p)))
      $ Object.unwrap o
  _ -> value

-- Assertions -----------------------------------------------------------------

-- | Asserts both directions of a codec against one JSON literal, which is the
-- shape almost every case in a @Parun.Codec.XSpec@ takes.
assertJsonCodec ::
  (Stack.HasCallStack, Monad m, Eq a, Show a) =>
  Spec.Spec m n ->
  (a -> Value.Value) ->
  (Value.Value -> Either Text.Text a) ->
  a ->
  String ->
  m ()
assertJsonCodec s enc dec x j = Stack.withFrozenCallStack $ do
  assertToJson s enc x j
  assertFromJson s dec j x

assertFromJson ::
  (Stack.HasCallStack, Monad m, Eq a, Eq b, Show a, Show b) =>
  Spec.Spec m n ->
  (Value.Value -> Either a b) ->
  String ->
  b ->
  m ()
assertFromJson s f j x = Stack.withFrozenCallStack $ do
  v <- assertJson s j
  Spec.assertEq s (f v) (Right x)

-- | Compares 'sortKeys'-normalized values, because key order is not a property
-- the codec has. The failure renders both sides as JSON rather than as
-- 'Value.Value', so a mismatch can be pasted back into the literal.
assertToJson ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  (a -> Value.Value) ->
  a ->
  String ->
  m ()
assertToJson s f x j = Stack.withFrozenCallStack $ do
  v <- assertJson s j
  Spec.assertBool
    s
    (sortKeys (f x) == sortKeys v)
    ("encoded " <> Text.unpack (Common.render (f x)) <> " but the literal says " <> j)

-- | Goes through 'Common.parse' rather than parsing itself, so a literal with
-- trailing garbage is a test failure instead of silently parsing as its prefix.
assertJson ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  String ->
  m Value.Value
assertJson s j = Stack.withFrozenCallStack $ case Common.parse (Text.pack j) of
  Left e -> Spec.assertFailure s $ "invalid JSON: " <> show j <> ": " <> show e
  Right v -> pure v

-- | A JSON object literal with members appended: @withMembers "{\"a\":1}"
-- "\"b\":2"@ is @{"a":1,"b":2}@. A base that is not an object literal yields
-- text no decoder accepts, so the assertion reading it fails.
withMembers :: String -> String -> String
withMembers base members = case List.unsnoc base of
  Just ("{", '}') -> "{" <> members <> "}"
  Just (open, '}') -> open <> "," <> members <> "}"
  _ -> "withMembers: not an object literal: " <> base

-- | 'assertJsonCodec' against a bundle rather than a loose pair, plus the
-- assertion only a bundle can make: that the encoder writes what the schema
-- claims. The schema assertion runs FIRST so that nothing ahead of it can
-- absorb a schema defect and report itself instead.
assertCodec ::
  (Stack.HasCallStack, Monad m, Eq a, Show a) =>
  Spec.Spec m n ->
  Codec.Codec a ->
  a ->
  String ->
  m ()
assertCodec s c x j = Stack.withFrozenCallStack $ do
  assertMatchesSchema s c x
  assertJsonCodec s (Codec.encode c) (Codec.decode c) x j

-- | Validates a codec's own encoding of a value against its own schema. This is
-- the pairing 'assertHasSchema' cannot make: a schema that renders is not a
-- schema that describes what the encoder writes.
assertMatchesSchema ::
  (Stack.HasCallStack, Applicative m) =>
  Spec.Spec m n ->
  Codec.Codec a ->
  a ->
  m ()
assertMatchesSchema s c x =
  Stack.withFrozenCallStack $
    Spec.assertEqWith
      s
      "schema"
      (Validate.validate (Define.run (Codec.schema c)) (Codec.encode c x))
      []

-- | Round-trips EVERY constructor of an all-nullary type through its codec, and
-- asserts that no two of them encode alike.
--
-- The exhaustive counterpart to the hand-written literal assertions beside it,
-- which are representative rather than complete -- Parun.Codec.SubtypeSpec covers
-- a fraction of its type. What it pins is the property 'Parun.JsonCodec.Arm.enum'
-- actually rests on: every constructor survives the trip, and the derived tags
-- are distinct. It cannot pin the tag STRINGS without restating 'show', which is
-- what the literal assertions are for.
assertEnumCodec ::
  forall m n a.
  (Stack.HasCallStack, Monad m, Bounded a, Enum a, Eq a, Show a) =>
  Spec.Spec m n ->
  Codec.Codec a ->
  m ()
assertEnumCodec s c = Stack.withFrozenCallStack $ assertValuesCodec s c ([minBound .. maxBound] :: [a])

-- | 'assertEnumCodec' over the given values: for a type with a payload, a
-- hand-written list of them.
assertValuesCodec :: (Stack.HasCallStack, Monad m, Eq a, Show a) => Spec.Spec m n -> Codec.Codec a -> [a] -> m ()
assertValuesCodec s c values = Stack.withFrozenCallStack $ do
  let encoded = fmap (Common.render . Codec.encode c) values
  Spec.assertEq s (traverse (Codec.decode c . Codec.encode c) values) (Right values)
  Spec.assertEq s (Foldable.length (Set.fromList encoded)) (Foldable.length encoded)

-- | Forces a codec's schema and checks only that it is an object. It asserts
-- nothing about the content, so editing a schema never edits a test -- but a
-- bottom fails here, and a definition that fails to terminate fails on the
-- suite's timeout. 'Define.toValue' applies 'Value.Object' before its list spine
-- is demanded, so pattern-matching the value (as 'Common.asObject' alone does)
-- forces only the outer tag, not the @$defs@ bodies inside it; rendering to text and
-- parsing it back walks the whole tree, which is what actually forces those.
-- What the schema SAYS is checked by 'assertMatchesSchema', against a value the
-- codec encoded.
assertHasSchema :: (Stack.HasCallStack, Applicative m) => Spec.Spec m n -> Codec.Codec a -> m ()
assertHasSchema s c =
  Stack.withFrozenCallStack $
    Spec.assertBool
      s
      (Either.isRight (Common.asObject =<< Common.parse (Common.render (Define.toValue (Define.run (Codec.schema c))))))
      "expected the schema to be an object"

-- Spec -----------------------------------------------------------------------

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.JsonCodec.Common" $ do
  Spec.describe s "parse" $ do
    Spec.it s "rejects trailing input" $
      Spec.assertBool s (Either.isLeft . Common.parse $ Text.pack "\"a\" x") "expected a parse failure"
    Spec.it s "round trips through render" $
      Spec.assertEq s (Common.parse (Common.render (Value.array [Value.integer 1]))) (Right (Value.array [Value.integer 1]))
    -- The array-of-integer case above exercises no string escaping, boolean,
    -- null, or nested object, so this is not a duplicate of it.
    Spec.it s "round trips a nested, heterogeneous value" $
      let v =
            Value.array
              [ Value.object [Value.pair "k" (Value.text (Text.pack "v\"x"))],
                Value.boolean True,
                Value.null
              ]
       in Spec.assertEq s (Common.parse (Common.render v)) (Right v)
    -- Parse must accept blanks on both sides of the document, not merely reject
    -- trailing garbage.
    Spec.it s "accepts surrounding blanks" $
      Spec.assertEq s (Common.parse (Text.pack " 1 ")) (Right (Value.integer 1))
    -- Each position is the one parsec reported for the same input.
    let position t = case Common.parse (Text.pack t) of
          Left e -> Text.unpack $ Text.takeWhile (/= ':') e
          Right _ -> "no failure"
    Spec.it s "reports where a nested failure happened" $
      Spec.assertEq s (position "{\"a\": [1, {\"b\": tru}]}") "(line 1, column 17)"
    Spec.it s "reports a failure past a committed decimal point" $
      Spec.assertEq s (position "[5.]") "(line 1, column 4)"
    Spec.it s "reports a failure past a trailing comma" $
      Spec.assertEq s (position "[1,]") "(line 1, column 4)"
    Spec.it s "reports a digit after a leading zero past it" $
      Spec.assertEq s (position "[05]") "(line 1, column 4)"
    Spec.it s "reports trailing input" $
      Spec.assertEq s (position "{} x") "(line 1, column 4)"
    Spec.it s "counts lines and tabs" $
      Spec.assertEq s (position "{\n\t\"a\": [1, 2, x]\n}") "(line 2, column 21)"

  Spec.describe s "parseMembers" $ do
    let kept = Common.parseMembers (Set.singleton (Text.pack "a")) . Text.pack
    Spec.it s "keeps the members named, whole, and passes over the rest" $
      Spec.assertEq s (kept " { \"b\" : [{\"a\": \"]\"}], \"a\" : {\"b\": 1} } ") (Right (Value.object [Value.pair "a" (Value.object [Value.pair "b" (Value.integer 1)])]))
    Spec.it s "refuses what follows the object" $
      Spec.assertBool s (Either.isLeft (kept "{} x")) "expected a parse failure"
  Spec.describe s "asInteger" $ do
    Spec.it s "words a refused value as JSON" $
      Spec.assertEq s (Common.asInteger (Value.array [Value.integer 1, Value.text (Text.pack "a")])) (Left (Text.pack "expected number but got [1,\"a\"]"))

  Spec.describe s "tagged" $ do
    Spec.it s "omits an absent value" $
      Spec.assertEq s (Common.render (Common.tagged "ManaValue" Nothing)) (Text.pack "{\"type\":\"ManaValue\"}")
    Spec.it s "includes a present value" $
      Spec.assertEq s (Common.render (Common.tagged "Literal" (Just (Value.integer 5)))) (Text.pack "{\"type\":\"Literal\",\"value\":5}")

  Spec.describe s "asTagged" $ do
    Spec.it s "returns a String tag" $
      Spec.assertEq s (Common.asTagged (Common.nullary "X")) (Right ("X", Nothing))
    -- The payload-bearing case, which the nullary tag above does not exercise.
    Spec.it s "reads back a tagged value's payload" $
      Spec.assertEq s (Common.asTagged (Common.tagged "Literal" (Just (Value.integer 5)))) (Right ("Literal", Just (Value.integer 5)))

  Spec.describe s "sortKeys" $ do
    Spec.it s "orders object keys" $
      Spec.assertEq
        s
        (sortKeys (Value.object [Value.pair "b" (Value.integer 1), Value.pair "a" (Value.integer 2)]))
        (Value.object [Value.pair "a" (Value.integer 2), Value.pair "b" (Value.integer 1)])
    -- sortKeys is load-bearing for every assertToJson in the codec's specs, so
    -- its own coverage stays thorough.
    Spec.it s "sorts nested objects" $
      Spec.assertEq
        s
        (sortKeys (Value.object [Value.pair "a" (Value.object [Value.pair "d" (Value.integer 2), Value.pair "c" (Value.integer 1)])]))
        (Value.object [Value.pair "a" (Value.object [Value.pair "c" (Value.integer 1), Value.pair "d" (Value.integer 2)])])
    Spec.it s "preserves array order" $
      Spec.assertEq
        s
        (sortKeys (Value.array [Value.integer 2, Value.integer 1]))
        (Value.array [Value.integer 2, Value.integer 1])
    Spec.it s "sorts objects inside arrays" $
      Spec.assertEq
        s
        (sortKeys (Value.array [Value.object [Value.pair "b" (Value.integer 2), Value.pair "a" (Value.integer 1)]]))
        (Value.array [Value.object [Value.pair "a" (Value.integer 1), Value.pair "b" (Value.integer 2)]])
    Spec.it s "leaves an already-sorted value alone" $
      let v = Value.object [Value.pair "a" (Value.integer 1), Value.pair "b" (Value.integer 2)]
       in Spec.assertEq s (sortKeys v) v
    Spec.it s "leaves scalars alone" $
      Spec.assertEq s (sortKeys Value.null) Value.null
    Spec.it s "is idempotent" $
      let v =
            Value.object
              [ Value.pair "b" (Value.object [Value.pair "d" (Value.integer 2), Value.pair "c" (Value.integer 1)]),
                Value.pair "a" Value.null
              ]
       in Spec.assertEq s (sortKeys (sortKeys v)) (sortKeys v)

  Spec.describe s "assertToJson"
    . Spec.it s "ignores object key order"
    $ assertToJson s id (Value.object [Value.pair "b" (Value.integer 1), Value.pair "a" (Value.integer 2)]) "{\"a\":2,\"b\":1}"

  Spec.describe s "defaultedField" $ do
    Spec.it s "supplies the default for an absent key" $
      Spec.assertEq s (Common.defaultedField "k" (0 :: Integer) Common.asInteger []) (Right 0)
    Spec.it s "decodes a present key" $
      Spec.assertEq s (Common.defaultedField "k" (0 :: Integer) Common.asInteger [Value.pair "k" (Value.integer 1)]) (Right 1)
    -- A present null goes to the decoder rather than short-circuiting to the
    -- default, which is what lets Common.maybe keep accepting an explicit null.
    Spec.it s "hands a present null to the decoder" $
      Spec.assertEq
        s
        (Common.defaultedField "k" (Just (1 :: Integer)) (Codec.decode (Common.maybe Common.integer)) [Value.pair "k" Value.null])
        (Right Nothing)
  Spec.describe s "defaultedField accepts the verbose form" $ do
    -- The key is PRESENT, so 'defaultedField' hands the value straight to the
    -- decoder; the result equals the default only because Common.maybe reads
    -- an explicit null as Nothing on its own.
    Spec.it s "an explicit null decodes to Nothing via Common.maybe, not via the default" $
      Spec.assertEq
        s
        (Common.defaultedField "k" Nothing (Codec.decode (Common.maybe Common.integer)) [Value.pair "k" Value.null])
        (Right (Nothing :: Maybe Integer))
    -- Same shape: Common.list on an explicit empty array, not the default.
    Spec.it s "an explicit empty array decodes to [] via Common.list, not via the default" $
      Spec.assertEq
        s
        (Common.defaultedField "k" [] (Codec.decode (Common.list Common.integer)) [Value.pair "k" (Value.array [])])
        (Right ([] :: [Integer]))
    -- An explicit null on a NON-Maybe defaulted field is an error, not the
    -- default: `defaultedField` reads absence directly, so a file that says
    -- `"keywords": null` is malformed rather than empty.
    Spec.it s "an explicit null on a non-Maybe defaulted field is an error" $
      Spec.assertBool
        s
        (Either.isLeft (Common.defaultedField "k" [] (Codec.decode (Common.list Common.integer)) [Value.pair "k" Value.null]))
        "expected a decode failure"

  Spec.describe s "tuple" $ do
    Spec.it s "round trips" $
      assertCodec s (Common.tuple Common.integer Common.integer) (1, 2) "[1,2]"
    Spec.it s "rejects a one-element array" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.tuple Common.integer Common.integer) =<< Common.parse (Text.pack "[1]")))
        "expected a decode failure"
    Spec.it s "rejects a three-element array" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.tuple Common.integer Common.integer) =<< Common.parse (Text.pack "[1,2,3]")))
        "expected a decode failure"

  Spec.describe s "natural"
    . Spec.it s "round trips"
    $ assertCodec s Common.natural 2 "2"

  Spec.describe s "word64" $ do
    Spec.it s "round trips its largest value" $
      assertCodec s Common.word64 maxBound "18446744073709551615"
    Spec.it s "rejects a number one past it rather than wrapping" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode Common.word64 =<< Common.parse (Text.pack "18446744073709551616")))
        "expected a decode failure"

  Spec.describe s "boolean" $ do
    -- Both constructors, since a codec that ignored its argument and always
    -- wrote 'false' would pass on 'False' alone.
    Spec.it s "round trips true" $
      assertCodec s Common.boolean True "true"
    Spec.it s "round trips false" $
      assertCodec s Common.boolean False "false"
    Spec.it s "rejects a non-boolean" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode Common.boolean =<< Common.parse (Text.pack "1")))
        "expected a decode failure"

  Spec.describe s "text" $ do
    -- An escape in the literal, so the case fails an implementation that went
    -- through 'show' rather than the JSON string encoder.
    Spec.it s "round trips" $
      assertCodec s Common.text (Text.pack "a\"b") "\"a\\\"b\""
    Spec.it s "rejects a non-string" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode Common.text =<< Common.parse (Text.pack "1")))
        "expected a decode failure"

  -- Descending and carrying a duplicate, unlike the ascending duplicate-free
  -- literals elsewhere in this file: 'list' preserves order and permits
  -- repeats, and an ascending duplicate-free case would still pass an
  -- implementation that reordered or deduplicated.
  Spec.describe s "list"
    . Spec.it s "round trips"
    $ assertCodec s (Common.list Common.integer) [3, 3, 1] "[3,3,1]"

  Spec.describe s "set" $ do
    Spec.it s "round trips" $
      assertCodec s (Common.set Common.integer) (Set.fromList [1, 2, 3]) "[1,2,3]"
    -- The schema says uniqueItems, so the decoder has to guarantee it: a
    -- repeated element is a decode failure, not a value that silently
    -- collapses.
    Spec.it s "rejects a repeated element on decode" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.set Common.integer) =<< Common.parse (Text.pack "[1,1,2]")))
        "expected a decode failure"

  Spec.describe s "seq"
    . Spec.it s "round trips"
    $ assertCodec s (Common.seq Common.integer) (Seq.fromList [1, 2, 3]) "[1,2,3]"

  Spec.describe s "nonEmpty" $ do
    Spec.it s "round trips" $
      assertCodec s (Common.nonEmpty Common.integer) (NonEmpty.fromList [1, 2, 3]) "[1,2,3]"
    Spec.it s "rejects an empty array" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.nonEmpty Common.integer) =<< Common.parse (Text.pack "[]")))
        "expected a decode failure"

  Spec.describe s "nonEmptyKeyedList" $ do
    Spec.it s "round trips" $
      assertCodec s (Common.nonEmptyKeyedList (Common.keyValue Common.integer Common.integer)) (Map.fromList [(1, 2)]) "[{\"key\":1,\"value\":2}]"
    Spec.it s "rejects an empty array" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.nonEmptyKeyedList (Common.keyValue Common.integer Common.integer)) =<< Common.parse (Text.pack "[]")))
        "expected a decode failure"

  Spec.describe s "multiset" $ do
    -- ONE entry per key, ascending, and the counts are given DESCENDING here so
    -- an encoder that emitted the map in traversal order would fail.
    Spec.it s "round trips to ascending order" $
      assertCodec
        s
        (Common.multiset Common.integer)
        (Map.fromList [(1, 2), (2, 1)] :: Map.Map Integer Natural.Natural)
        "[{\"key\":1,\"value\":2},{\"key\":2,\"value\":1}]"
    -- A ZERO count is sayable, which the repeat encoding this replaced could not
    -- express at all: Parun.Engine.Damage spends a shield counter with Map.insert
    -- rather than pruning the entry, so a game state really holds one (#126).
    Spec.it s "keeps a zero count" $
      assertCodec
        s
        (Common.multiset Common.integer)
        (Map.fromList [(1, 0)] :: Map.Map Integer Natural.Natural)
        "[{\"key\":1,\"value\":0}]"
    -- Rejected rather than summed, which is 'set''s reason: one map, one
    -- spelling.
    Spec.it s "rejects a repeated key" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.multiset Common.integer) =<< Common.parse (Text.pack "[{\"key\":1,\"value\":1},{\"key\":1,\"value\":2}]")))
        "expected a decode failure"
  Spec.describe s "repeats" $ do
    -- Ascending by element and one entry per instance, which is what keeps a card
    -- file that names each keyword once reading exactly as it did under 'set'.
    Spec.it s "round trips a repeated element" $
      assertCodec
        s
        (Common.repeats Common.integer)
        (Map.fromList [(1, 3), (2, 1)] :: Map.Map Integer Natural.Natural)
        "[1,1,1,2]"
    -- 'set' would reject this array; that this one sums it is the whole point.
    Spec.it s "decodes an array whose repeats are not adjacent" $
      Spec.assertEq
        s
        (Codec.decode (Common.repeats Common.integer) =<< Common.parse (Text.pack "[2,1,2]"))
        (Right (Map.fromList [(1, 1), (2, 2)] :: Map.Map Integer Natural.Natural))
    -- The trade against 'multiset', stated as a test rather than only in prose: a
    -- zero count writes nothing, so it is not a value this spelling can carry
    -- back (Parun.Types.Face.keywords never holds one).
    Spec.it s "writes nothing for a zero count" $
      Spec.assertEq
        s
        (Common.render (Codec.encode (Common.repeats Common.integer) (Map.fromList [(1, 0)] :: Map.Map Integer Natural.Natural)))
        (Text.pack "[]")
  Spec.describe s "textMap" $ do
    -- Written in ascending key order rather than the map's traversal order, so
    -- the render is canonical. The entries are given in DESCENDING order here,
    -- so an encoder that emitted them as it found them fails.
    Spec.it s "encodes in ascending key order" $
      Spec.assertEq
        s
        (Common.render (Codec.encode (Common.textMap id Right Common.integer) (Map.fromList [(Text.pack "z", 1), (Text.pack "a", 2)])))
        (Text.pack "{\"a\":2,\"z\":1}")
    Spec.it s "round trips" $
      Spec.assertEq
        s
        (Codec.decode (Common.textMap id Right Common.integer) =<< Common.parse (Text.pack "{\"a\":2,\"z\":1}"))
        (Right (Map.fromList [(Text.pack "a", 2), (Text.pack "z", 1)]))
    Spec.it s "decodes the empty object" $
      Spec.assertEq
        s
        (Codec.decode (Common.textMap id Right Common.integer) =<< Common.parse (Text.pack "{}"))
        (Right Map.empty :: Either Text.Text (Map.Map Text.Text Integer))
    -- Parun.Json.Object does not dedupe, so a repeated key genuinely reaches the
    -- decoder. Rejected rather than letting the first win, which is Common.set's
    -- posture for the same reason.
    Spec.it s "rejects a repeated key" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.textMap id Right Common.integer) =<< Common.parse (Text.pack "{\"a\":1,\"a\":2}")))
        "expected a decode failure"
    Spec.it s "rejects an array" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode (Common.textMap id Right Common.integer) =<< Common.parse (Text.pack "[]")))
        "expected a decode failure"
    -- The bundle carries the pair's behaviour plus a Schema.mapOf schema, which
    -- is the half the loose pair could not supply.
    Spec.it s "the bundle round trips" $
      assertCodec
        s
        (Common.textMap id Right Common.integer)
        (Map.fromList [(Text.pack "a", 2), (Text.pack "z", 1)])
        "{\"a\":2,\"z\":1}"
    Spec.it s "the bundle's schema is mapOf over the value schema" $
      Spec.assertEq
        s
        (Define.run (Codec.schema (Common.textMap id Right Common.integer)))
        (Define.run (fmap Schema.mapOf (Codec.schema Common.integer)))

  Spec.describe s "naturalMap" $ do
    let codec = Common.naturalMap Common.natural Common.integer
        entries = Map.fromList [(2, 3), (10, 4)] :: Map.Map Natural.Natural Integer
    -- Keys 2 and 10 sort the other way as TEXT, so an encoder that ordered the
    -- keys by their renderings rather than by the map fails here. 100 would
    -- render as 1e2 if the key went through Value.encode.
    Spec.it s "keys by the decimal rendering, ascending numerically" $
      Spec.assertEq
        s
        (Common.render (Codec.encode codec (Map.insert 100 5 entries)))
        (Text.pack "{\"2\":3,\"10\":4,\"100\":5}")
    Spec.it s "the bundle round trips" $
      assertCodec s codec entries "{\"2\":3,\"10\":4}"
    -- The mutation target: a total wrap would fold this to a key rather than
    -- rejecting it, and no round trip can catch that because the encoder never
    -- writes such a key.
    Spec.it s "rejects a key that is not a number" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"abc\":1}")))
        "expected a decode failure"
    Spec.it s "rejects a key that is a number the key codec refuses" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"-1\":1}")))
        "expected a decode failure"
    -- Two spellings of one number are one KEY, so this is the repeated-key
    -- check doing the work no canonical-format check was added for.
    Spec.it s "rejects two spellings of one key" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"1\":1,\"1e0\":2}")))
        "expected a decode failure"
    Spec.it s "the schema constrains the keys to the decimal pattern" $
      Spec.assertEq
        s
        (Define.run (Codec.schema codec))
        (Define.run (fmap (Schema.mapOfKeys (Schema.matching Common.naturalKeyPattern)) (Codec.schema Common.integer)))
    -- The pairing the schema equality cannot make: that the published schema
    -- actually REJECTS the key the decoder rejects, so the two agree in the
    -- direction Common.textMap's comment cares about.
    Spec.it s "the schema rejects a key that is not a number" $
      Spec.assertBool
        s
        ( Either.either
            (const False)
            (not . Foldable.null . Validate.validate (Define.run (Codec.schema codec)))
            (Common.parse (Text.pack "{\"abc\":1}"))
        )
        "expected the schema to reject the key"
    Spec.it s "the schema accepts what the encoder writes" $
      Spec.assertEq
        s
        (Validate.validate (Define.run (Codec.schema codec)) (Codec.encode codec entries))
        []

  Spec.describe s "assertMatchesSchema" $ do
    -- A capturing spec, so that a FAILING assertion is a value rather than the
    -- end of the run. Parun.Spec's assertFailure is polymorphic in its result,
    -- which makes Either's Left a lawful implementation of it.
    let capture =
          Spec.MkSpec
            { Spec.assertFailure = Left,
              Spec.describe = \_ x -> x,
              Spec.it = \_ x -> x
            }
        -- Deliberately self-contradictory: the encoder writes a number where
        -- the schema says string. No codec built from the combinators above can
        -- be, which is why this one is assembled by hand.
        inconsistent =
          Codec.MkCodec
            { Codec.encode = \() -> Value.integer 1,
              Codec.decode = \_ -> Right (),
              Codec.schema = pure Schema.string
            }
    Spec.it s "passes a codec that agrees with its schema" $
      Spec.assertEq s (assertMatchesSchema capture Common.integer 1) (Right ())
    Spec.it s "fails a codec whose encoder contradicts its schema" $
      Spec.assertBool
        s
        (Either.isLeft (assertMatchesSchema capture inconsistent ()))
        "expected the assertion to fail"
    -- The wiring rather than the helper: assertCodec is what every per-type
    -- spec calls, so dropping its schema step would leave this green.
    Spec.it s "assertCodec checks the schema" $
      Spec.assertBool
        s
        (Either.isLeft (assertCodec capture inconsistent () "1"))
        "expected the assertion to fail"
