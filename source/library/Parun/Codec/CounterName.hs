{-# LANGUAGE Safe #-}

module Parun.Codec.CounterName where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindFamily as CounterKindFamily
import qualified Parun.Types.CounterName as CounterName

-- | A bare string on the wire, filed in @$defs@ under its own name, exactly as
-- 'Parun.Codec.AbilityName' is.
--
-- The rejection lives in the INNER codec rather than in the wrap, because
-- 'Common.wrapper' takes a total injection and so cannot fail.
codec :: Codec.Codec CounterName.CounterName
codec = Common.wrapper unreserved CounterName.UnsafeMkCounterName CounterName.unwrap

-- | 'Common.text' with its decoder tightened by 'make': a card naming a
-- spelling 'Parun.Types.CounterKind' already has a constructor for fails to
-- DECODE, so the corpus cannot hold two kinds for one rules object (CR 122.1).
--
-- The schema still says only "string", so the decoder is deliberately STRICTER
-- than the schema claims, against 'Parun.JsonCodec.Common''s principle: stating
-- 'reserved' there would be a second copy of the list.
unreserved :: Codec.Codec Text.Text
unreserved =
  Common.text
    { Codec.decode = \value -> CounterName.unwrap <$> (Common.asText value >>= make)
    }

-- | The only door into 'Parun.Types.CounterName.CounterName'. Rejects a
-- 'reserved' spelling, and rejects the empty name, which no card prints and
-- which would read as "the counter with no name".
--
-- It lives in the codec rather than beside the type because 'reserved' does:
-- card data is the only thing that names a counter, and this is where card data
-- comes in.
make :: Text.Text -> Either Text.Text CounterName.CounterName
make text
  | Text.null text = Left (Text.pack "CounterName: a counter's name must not be empty")
  | Set.member text reserved || powerToughnessSpelling text || baseSpelling text =
      Left
        ( Text.pack "CounterName: CR 122.1 makes counters with the same name interchangeable, and Parun.Types.CounterKind already names "
            <> text
        )
  | otherwise = Right (CounterName.UnsafeMkCounterName text)

-- | The spellings a card may NOT name, because 'Parun.Types.CounterKind'
-- already has a constructor for each: @Named "flying"@ beside @Keyword Flying@
-- would be two Map keys on @Object.counters@ for one rules object (CR 122.1),
-- and every count read would split between them. DERIVED from 'spellings', so a
-- new kind cannot be missed.
--
-- A blocklist cannot be complete against CR 122.1b's "any variants of those
-- keywords": 'spellings' reserves the fifteen keywords the rule spells out, and
-- a variant ("hexproof from black") goes through, to be caught in card review.
reserved :: Set.Set Text.Text
reserved = foldMap spellings [minBound .. maxBound]

-- | What a card prints for each kind. No wildcard, so a new family has to be
-- spelled here before this module compiles.
--
-- 'CounterKindFamily.Named' answers the empty set, since reserving the names
-- 'make' checks would reserve every name. 'CounterKindFamily.PowerToughness'
-- and 'CounterKindFamily.BasePowerToughness' do too, their open sets of
-- spellings rejected by 'powerToughnessSpelling' and 'baseSpelling' instead.
spellings :: CounterKindFamily.CounterKindFamily -> Set.Set Text.Text
spellings family =
  let one = Set.singleton . Text.pack
   in case family of
        CounterKindFamily.PlusOnePlusOne -> one "+1/+1"
        CounterKindFamily.MinusOneMinusOne -> one "-1/-1"
        -- CR 122.1b's fifteen, in the rule's own order. The payload is dropped by
        -- 'familyOf', so one arm answers for every keyword counter -- which is why
        -- this arm is a list where the others are a single spelling.
        CounterKindFamily.Keyword ->
          Set.fromList $
            fmap
              Text.pack
              [ "flying",
                "first strike",
                "double strike",
                "deathtouch",
                "decayed",
                "exalted",
                "haste",
                "hexproof",
                "indestructible",
                "lifelink",
                "menace",
                "reach",
                "shadow",
                "trample",
                "vigilance"
              ]
        CounterKindFamily.Loyalty -> one "loyalty"
        CounterKindFamily.Lore -> one "lore"
        CounterKindFamily.Defense -> one "defense"
        CounterKindFamily.Time -> one "time"
        CounterKindFamily.Fade -> one "fade"
        CounterKindFamily.Age -> one "age"
        CounterKindFamily.Shield -> one "shield"
        CounterKindFamily.Finality -> one "finality"
        CounterKindFamily.Stun -> one "stun"
        CounterKindFamily.Level -> one "level"
        CounterKindFamily.Hone -> one "hone"
        -- CR 122.1a's +X/+Y is an open set of spellings, so 'make' rejects the
        -- pattern instead ('powerToughnessSpelling').
        CounterKindFamily.PowerToughness -> Set.empty
        CounterKindFamily.BasePowerToughness -> Set.empty
        CounterKindFamily.Named -> Set.empty

-- | Parun.Engine.Keyword.familyOf's twin, one layer down because 'reserved' is
-- needed here. Exhaustive and wildcard-free: it makes a new
-- 'CounterKind.CounterKind' constructor a compile error rather than a silently
-- unreserved spelling.
--
-- No production caller, deliberately; the spec is its only user. Deleting it as
-- unused silently reopens #2062, and no unused-binding warning fires here (the
-- module has no export list).
familyOf :: CounterKind.CounterKind keyword -> CounterKindFamily.CounterKindFamily
familyOf kind = case kind of
  CounterKind.PlusOnePlusOne -> CounterKindFamily.PlusOnePlusOne
  CounterKind.MinusOneMinusOne -> CounterKindFamily.MinusOneMinusOne
  CounterKind.Keyword _ -> CounterKindFamily.Keyword
  CounterKind.Loyalty -> CounterKindFamily.Loyalty
  CounterKind.Lore -> CounterKindFamily.Lore
  CounterKind.Defense -> CounterKindFamily.Defense
  CounterKind.Time -> CounterKindFamily.Time
  CounterKind.Fade -> CounterKindFamily.Fade
  CounterKind.Age -> CounterKindFamily.Age
  CounterKind.Shield -> CounterKindFamily.Shield
  CounterKind.Finality -> CounterKindFamily.Finality
  CounterKind.Stun -> CounterKindFamily.Stun
  CounterKind.Level -> CounterKindFamily.Level
  CounterKind.Hone -> CounterKindFamily.Hone
  CounterKind.BasePowerToughness _ _ -> CounterKindFamily.BasePowerToughness
  CounterKind.UnsafePowerToughness _ _ -> CounterKindFamily.PowerToughness
  CounterKind.Named _ -> CounterKindFamily.Named

-- | CR 122.1a's "+X/+Y" or "-X/-Y" spelling, which
-- 'Parun.Types.CounterKind.powerToughness' already names whatever the numbers.
powerToughnessSpelling :: Text.Text -> Bool
powerToughnessSpelling text =
  let signed part = case Text.uncons part of
        Just (sign, digits) -> Foldable.elem sign ("+-" :: String) && not (Text.null digits) && Text.all (\x -> Foldable.elem x ("0123456789" :: String)) digits
        Nothing -> False
   in case Text.Extra.splitOn (pure '/') text of
        [power, toughness] -> signed power && signed toughness
        _ -> False

-- | The "base power 4" or "base toughness 4" spelling, which
-- 'Parun.Types.CounterKind.BasePowerToughness' already names.
baseSpelling :: Text.Text -> Bool
baseSpelling text = Foldable.any (\word -> Text.isPrefixOf (Text.pack word) text) ["base power ", "base toughness "]
