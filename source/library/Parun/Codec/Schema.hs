{-# LANGUAGE Safe #-}

-- | The one JSON Schema document `parun schema` emits: a card or a scenario,
-- both formats' definitions built in one run so a shape both use is filed once.
module Parun.Codec.Schema where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Scenario as Scenario
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.JsonSchema.Name as Name
import qualified Parun.JsonSchema.Schema as Schema

-- | 'Schema.OneOf', the only union 'Schema.Schema' writes: a card requires
-- "faces" and a scenario "description", and neither root has the other's
-- key, so no file is both (Parun.CardsSpec's "schema").
document :: Define.Document
document = Define.MkDocument {Define.root = Schema.OneOf [card, scenario], Define.definitions = snd built}

-- | The card format's root: 'document' with this root checks a card alone,
-- reporting its own failures rather than a failed one-of. Card rather than
-- Printing because Parun.Registry.parseCard, which reads a committed file,
-- decodes a Card; the two write the same wire.
card :: Schema.Schema
card = fst (fst built)

-- | The scenario format's root, for 'card''s reason.
scenario :: Schema.Schema
scenario = snd (fst built)

built :: ((Schema.Schema, Schema.Schema), Map.Map Name.Name Schema.Schema)
built = Define.runWith ((,) <$> Codec.schema Card.codec <*> Codec.schema Scenario.codec)
