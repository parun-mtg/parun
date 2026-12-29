{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | Building a codec for a tagged sum from its arms.
--
-- A decoder, an encoder and a schema all come off the arm list, so a tag
-- string, a payload codec and a payload's structure are each written once
-- (#1461).
--
-- An arm list cannot itself be checked against the type, so 'tagged' takes a
-- TOTAL tag function beside it, with no wildcard: a constructor added with no
-- arm is then an @-Wincomplete-patterns@ error in the codec module.
-- 'Parun.JsonCodec.ArmSpec'\'s "an unmatched value encodes as a document that
-- will not decode" pins the remaining gap, a tag function naming a tag the arm
-- list does not carry.
--
-- An arm may decline a value its tag names -- 'Parun.Codec.CostComponent'\'s
-- @DiscardThis@ writes only one of its two causes.
module Parun.JsonCodec.Arm where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.JsonSchema.Name as Name
import qualified Parun.JsonSchema.Schema as Schema

-- | ONE shape for every arm; they differ only in what the @value@ key may be.
-- The decoder and the projection are stored with the element codec ALREADY
-- APPLIED, which keeps the payload type from needing an existential.
--
-- Both directions speak @Maybe Value.Value@: 'Nothing' is a bare tag, 'Just' a
-- @value@ key.
data Arm a = MkArm
  { tag :: Text.Text,
    -- | The @value@ key if the document had one. What an absence MEANS is the
    -- arm's own business: a nullary arm ignores it, a required one fails, an
    -- optional one reads it as 'Nothing'.
    decodeValue :: Maybe Value.Value -> Either Text.Text a,
    valueSchema :: ValueSchema,
    -- | 'Nothing' when this arm does not describe the value at all, which is
    -- how 'tagged' picks the arm that does.
    projectValue :: a -> Maybe (Maybe Value.Value)
  }

-- | Whether an arm's tagged object carries a @value@, and whether it must.
-- The one axis the three arm shapes differ on, and the only one that could not
-- collapse: a nullary arm's schema names no @value@ property AT ALL, which is
-- different from naming an optional one.
data ValueSchema
  = NoValue
  | RequiredValue (Define.SchemaM Schema.Schema)
  | OptionalValue (Define.SchemaM Schema.Schema)

-- | A nullary arm derives its own matcher from 'Eq', so its call sites do not
-- change: there is no payload to project, and the value it carries is the only
-- thing it could match. Its decode IGNORES a @value@ that is present, rather
-- than rejecting it.
nullary :: (Eq a) => String -> a -> Arm a
nullary t x =
  MkArm
    { tag = Text.pack t,
      decodeValue = \_ -> Right x,
      valueSchema = NoValue,
      projectValue = \y -> if y == x then Just Nothing else Nothing
    }

-- | @inject@ and @project@ are inverses: @project@ is what makes this arm
-- encodable, and it answers 'Nothing' for every OTHER constructor of the type.
payload :: String -> Codec.Codec b -> (b -> a) -> (a -> Maybe b) -> Arm a
payload t c inject project =
  MkArm
    { tag = Text.pack t,
      decodeValue = \mv -> Common.withValue mv (fmap inject . Codec.decode c),
      valueSchema = RequiredValue (Codec.schema c),
      projectValue = fmap (Just . Codec.encode c) . project
    }

-- | A payload arm whose @value@ key may be absent as well as present, both
-- under the same tag: CR 702.11b's bare hexproof and CR 702.11d's "hexproof
-- from [quality]" are one constructor.
--
-- @project@ answers @Just Nothing@ for the bare tag and @Just (Just b)@ for the
-- one that writes a value; 'Nothing' means some other constructor entirely.
optionalPayload :: String -> Codec.Codec b -> (Maybe b -> a) -> (a -> Maybe (Maybe b)) -> Arm a
optionalPayload t c inject project =
  MkArm
    { tag = Text.pack t,
      decodeValue = fmap inject . traverse (Codec.decode c),
      valueSchema = OptionalValue (Codec.schema c),
      projectValue = fmap (fmap (Codec.encode c)) . project
    }

-- | The arm's half of encoding: 'Nothing' when this arm does not describe the
-- value, so 'tagged' can take the first that does.
armEncode :: Arm a -> a -> Maybe Value.Value
armEncode arm x = fmap (Common.taggedText (tag arm)) (projectValue arm x)

-- | 'taggedWith' with the encoder derived from @tagOf@ and the arms' matchers:
-- the tag function picks the arm, the arm's matcher extracts the payload.
-- @tagOf@ is not used for decoding or for the schema, which derive from the arm
-- list alone (#1461).
--
-- An unmatched value -- no arm under that tag, or an arm whose matcher declines
-- it -- encodes as @{}@, deliberately the one object 'Common.asTagged' rejects,
-- so the gap fails the moment anything round-trips it.
tagged :: (Typeable.Typeable a) => (a -> String) -> [Arm a] -> Codec.Codec a
tagged tagOf arms =
  let byTag = armsByTag arms
   in taggedWith
        (\x -> Maybe.fromMaybe (Value.object []) (Map.lookup (Text.pack (tagOf x)) byTag >>= (\y -> armEncode y x)))
        arms

-- | Each tag's first arm, built once per codec rather than scanned for at
-- every value.
armsByTag :: [Arm a] -> Map.Map Text.Text (Arm a)
armsByTag arms = Map.fromListWith (\_ earlier -> earlier) (fmap (\arm -> (tag arm, arm)) arms)

-- | 'tagged' with the encoder written out instead of derived. 'enum' uses it
-- because a derived encoder would scan every constructor, which for
-- Parun.Types.Subtype is several hundred 'Eq' tests per value.
--
-- Assumes distinct tags across @arms@: decoding takes the first arm under a
-- tag, and 'armSchema' does not dedupe, so a duplicate emits two identical
-- 'Schema.oneOf' branches that nothing validates against.
--
-- A 'payload' tag missing its @value@ reports 'Common.withValue''s @"missing
-- tagged value"@, not an unknown tag; an 'optionalPayload' tag takes the
-- absence as 'Nothing'.
taggedWith :: forall a. (Typeable.Typeable a) => (a -> Value.Value) -> [Arm a] -> Codec.Codec a
taggedWith enc arms =
  let proxy = Typeable.Proxy :: Typeable.Proxy a
      name = Text.unpack . Name.unwrap $ Name.typeName proxy
      byTag = armsByTag arms
   in Codec.MkCodec
        { Codec.encode = enc,
          Codec.decode = \value -> do
            (t, mv) <- Common.asTaggedText value
            case Map.lookup t byTag of
              Nothing -> Left . Text.pack $ "unknown " <> name <> ": " <> Text.unpack t
              Just arm -> decodeValue arm mv,
          Codec.schema = Define.define (Name.typeName proxy) $ do
            schemas <- traverse armSchema arms
            pure (Schema.oneOf schemas)
        }

-- | The whole codec for an ALL-NULLARY sum, derived from the datatype: every
-- value is its bare tag, a string (#2171).
--
-- DERIVED 'Show' IS THE WIRE FORMAT: renaming a constructor renames its tag,
-- and so silently breaks every card file that names it.
--
-- The decoder also reads the older @{"type": tag}@ object, and the schema
-- admits it. A nullary arm of a MIXED sum stays an object: that is 'tagged'\'s
-- format, not this.
enum :: (Bounded a, Enum a, Eq a, Show a, Typeable.Typeable a) => Codec.Codec a
enum = enumWith show [minBound .. maxBound]

-- | 'enum' over the values listed, each tagged as named: for a type that has
-- lost @Enum@ to a payload of its own nullary sum, its every value still a
-- bare tag (Parun.Codec.GroupQuantifier).
enumWith :: forall a. (Eq a, Typeable.Typeable a) => (a -> String) -> [a] -> Codec.Codec a
enumWith tagOf values =
  let codec = taggedWith (Value.string . tagOf) (fmap (\c -> nullary (tagOf c) c) values)
      tags = fmap (Schema.constant . Text.pack . tagOf) values
      byTag = Map.fromList (fmap (\c -> (Text.pack (tagOf c), c)) values)
      name = Text.unpack . Name.unwrap $ Name.typeName (Typeable.Proxy :: Typeable.Proxy a)
   in codec
        { Codec.decode = \value -> case value of
            Value.String s -> maybe (Left . Text.pack $ "unknown " <> name <> ": " <> Text.unpack (String.unwrap s)) Right (Map.lookup (String.unwrap s) byTag)
            _ -> Codec.decode codec value,
          Codec.schema =
            Define.define (Name.typeName (Typeable.Proxy :: Typeable.Proxy a)) . pure $
              Schema.oneOf
                [ Schema.oneOf tags,
                  Schema.object [Value.pair "type" (Schema.oneOf tags)] [Common.typeKey]
                ]
        }

-- | The arms EXTERNALLY tagged, for a document people write by hand: a nullary
-- arm is its bare tag, a payload arm an object whose one key is its tag. The
-- arms, @tagOf@ and an unmatched value behave as in 'tagged'. An
-- 'optionalPayload' arm reads both shapes, bare when it has no value.
--
-- The schema does not forbid a second key the decoder rejects: two arms' keys
-- in one object match two branches of the @oneOf@ and fail it anyway.
keyed :: forall a. (Typeable.Typeable a) => (a -> String) -> [Arm a] -> Codec.Codec a
keyed tagOf arms =
  let codec = keyedAnonymous tagOf arms
   in codec {Codec.schema = Define.define (Name.typeName (Typeable.Proxy :: Typeable.Proxy a)) (Codec.schema codec)}

-- | 'keyed' not filed in @$defs@, on 'anonymous'\'s ground: for a second wire
-- format of a type that already has one there. Parun.Codec.Phase's flat step
-- names are the caller.
keyedAnonymous :: (a -> String) -> [Arm a] -> Codec.Codec a
keyedAnonymous tagOf arms =
  let byTag = armsByTag arms
   in Codec.MkCodec
        { Codec.encode = \x ->
            let written = do
                  arm <- Map.lookup (Text.pack (tagOf x)) byTag
                  mv <- projectValue arm x
                  pure $ case mv of
                    Nothing -> Value.text (tag arm)
                    Just v -> Value.object [Pair.MkPair (String.MkString (tag arm)) v]
             in Maybe.fromMaybe (Value.object []) written,
          Codec.decode = \value -> do
            (t, mv) <- case value of
              Value.String _ -> fmap (\t -> (t, Nothing)) (Common.asText value)
              _ -> do
                ps <- Common.asObject value
                case ps of
                  [p] -> Right (String.unwrap (Pair.name p), Just (Pair.value p))
                  _ -> Left . Text.pack $ "expected a string or an object with one key but got " <> Text.unpack (Common.render value)
            case Map.lookup t byTag of
              Nothing -> Left . Text.pack $ "unknown tag: " <> Text.unpack t
              Just arm -> decodeValue arm mv,
          Codec.schema = fmap (Schema.oneOf . Foldable.concat) (traverse keyedSchema arms)
        }

keyedSchema :: Arm a -> Define.SchemaM [Schema.Schema]
keyedSchema arm =
  let bare = Schema.constant (tag arm)
      wrapped s = Schema.object [Pair.MkPair (String.MkString (tag arm)) s] [tag arm]
   in case valueSchema arm of
        NoValue -> pure [bare]
        RequiredValue s -> fmap (pure . wrapped) s
        OptionalValue s -> fmap (\x -> [bare, wrapped x]) s

armSchema :: Arm a -> Define.SchemaM Schema.Schema
armSchema arm = case valueSchema arm of
  NoValue -> pure (armObject (tag arm) Nothing)
  RequiredValue s -> fmap (armObject (tag arm) . Just) s
  OptionalValue s -> fmap (armObjectOptional (tag arm)) s

-- | No @additionalProperties: false@: 'Common.asTagged' ignores unknown keys,
-- and a nullary arm ignores a @value@ outright, so forbidding them would reject
-- documents the decoder accepts. @value@ IS required on a payload arm, because
-- 'Common.withValue' fails without it -- 'armObjectOptional' is the one arm
-- shape where it is not.
armObject :: Text.Text -> Maybe Schema.Schema -> Schema.Schema
armObject t ms =
  let typePair = Value.pair "type" (Schema.constant t)
   in case ms of
        Nothing -> Schema.object [typePair] [Common.typeKey]
        Just s ->
          Schema.object
            [typePair, Value.pair "value" s]
            [Common.typeKey, Common.valueKey]

-- | 'armObject'\'s payload case with @value@ NOT in @required@, for
-- 'OptionalPayload': the decoder accepts an absent @value@, so a schema that
-- required it would reject a document the codec itself writes and reads.
armObjectOptional :: Text.Text -> Schema.Schema -> Schema.Schema
armObjectOptional t s =
  let typePair = Value.pair "type" (Schema.constant t)
   in Schema.object
        [typePair, Value.pair "value" s]
        [Common.typeKey]
