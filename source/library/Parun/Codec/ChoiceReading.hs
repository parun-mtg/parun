{-# LANGUAGE Safe #-}

module Parun.Codec.ChoiceReading where

import qualified Data.Text as Text
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonSchema.Schema as Schema
import qualified Parun.Types.ChoiceReading as ChoiceReading

-- | A bare string: an ordinal as Parun.Codec.ChoiceOrdinal writes it, or
-- @"AnyChoice"@ or @"CandidateOwner"@.
codec :: Codec.Codec ChoiceReading.ChoiceReading
codec =
  let anyTag = "AnyChoice"
      ownerTag = "CandidateOwner"
   in Codec.MkCodec
        { Codec.encode = \x -> case x of
            ChoiceReading.At ordinal -> Codec.encode ChoiceOrdinal.codec ordinal
            ChoiceReading.AnyChoice -> Value.string anyTag
            ChoiceReading.CandidateOwner -> Value.string ownerTag,
          Codec.decode = \value -> case () of
            _
              | value == Value.string anyTag -> Right ChoiceReading.AnyChoice
              | value == Value.string ownerTag -> Right ChoiceReading.CandidateOwner
              | otherwise -> fmap ChoiceReading.At (Codec.decode ChoiceOrdinal.codec value),
          Codec.schema = fmap (\ordinal -> Schema.oneOf [ordinal, Schema.constant (Text.pack anyTag), Schema.constant (Text.pack ownerTag)]) (Codec.schema ChoiceOrdinal.codec)
        }
