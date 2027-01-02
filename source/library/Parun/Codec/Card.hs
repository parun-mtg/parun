{-# LANGUAGE Safe #-}

-- | Where the card knot is tied: @Parun.Codec.Face@ carries the printed
-- characteristics and is parametric in the card codec, and this module passes
-- its own back in.
--
-- Every @Parun.Types.*@ module stays JSON-free. Casing on an effect's identity
-- anywhere under @Parun.Codec@ is open-half machinery, not the rules core.
module Parun.Codec.Card where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.Face as Face
import qualified Parun.Codec.Layout as Layout
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Layout as Layout

-- | RECURSIVE: 'codec' names itself, which is the knot. It terminates for
-- Parun.Codec.Effect's reason -- 'Fields.object' reaches WHNF as a
-- 'Codec.MkCodec' without forcing its field list, and 'Define.define' registers
-- this type's name before running the schema body, so the re-entry emits a
-- @$ref@.
codec :: Codec.Codec Card.Card
codec = Fields.object (fields id)

-- | A card's keys, read off whatever record holds it -- Parun.Codec.Printing
-- writes them beside a printing's own.
fields :: (o -> Card.Card) -> Fields.Fields o Card.Card
fields project =
  Card.MkCard
    -- CR 709-723: Normal is the absence of a card saying otherwise, so it is a
    -- default rather than a required key and most single-face files say nothing
    -- about it.
    <$> Fields.defaulted "layout" Layout.Normal Layout.codec (Card.layout . project)
    -- Common.nonEmpty rejects an empty array, which is where the at-least-one-face
    -- invariant is enforced -- the UnsafeX posture Parun.Types.Modal's modes field
    -- documents.
    <*> Fields.required "faces" (Common.nonEmpty (Face.codec codec)) (Card.faces . project)
    -- A real card says nothing, so the key is a default.
    <*> Fields.defaulted "synthetic" False Common.boolean (Card.synthetic . project)
    <*> Fields.defaulted "unCard" False Common.boolean (Card.unCard . project)
    -- Only the second card of a name or file slug says anything.
    <*> Fields.defaulted "variant" Nothing (Common.maybe Common.text) (Card.variant . project)

-- | CR 108.1: a card file's text read as far as a judgment of the reference by
-- its characteristics reads it (Parun.Engine.Filter.readsCharacteristicsOnly).
-- A meld card is read whole, since its combined back face, whose name can be
-- chosen (CR 201.4e), is inside an ability.
decodeCharacteristics :: Text.Text -> Either Text.Text Card.Card
decodeCharacteristics contents = do
  card <- decodeKeeping characteristicKeys contents
  case Card.layout card of
    Layout.Meld {} -> Common.parse contents >>= Codec.decode codec
    _ -> pure card

-- | A card file's text, each face read from these keys alone and the rest
-- passed over unparsed: its abilities are most of the text. Decode only: no
-- card is written this way.
decodeKeeping :: Set.Set Text.Text -> Text.Text -> Either Text.Text Card.Card
decodeKeeping kept contents = Common.parseKeeping (Text.pack "faces") kept contents >>= Codec.decode codec

-- | The face keys 'decodeCharacteristics' reads: what
-- Parun.Engine.Projection.View.viewOfCard builds a face's names, types,
-- subtypes and colours from, devoid and changeling being keywords (CR 702.114a,
-- 702.73a).
characteristicKeys :: Set.Set Text.Text
characteristicKeys = Set.fromList (fmap Text.pack ["name", "typeLine", "manaCost", "colorIndicator", "characteristicColors", "keywords"])

-- | The face keys a card is printed from: what Parun.Web.CardIndex.entryOf
-- builds all of an entry but its choices from.
printedKeys :: Set.Set Text.Text
printedKeys = Set.fromList (fmap Text.pack ["name", "typeLine", "manaCost", "oracleText", "power", "toughness", "loyalty", "defense", "vanguard"])
