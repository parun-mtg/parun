{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.VanillaCreatureToken where

import qualified Data.Set as Set
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

-- | A bare object keyed by the record's field names; a colorless token elides
-- its colors.
codec :: Codec.Codec VanillaCreatureToken.VanillaCreatureToken
codec = Fields.object $ do
  colors <- Fields.defaulted "colors" Set.empty (Common.set Color.codec) VanillaCreatureToken.colors
  subtypes <- Fields.required "subtypes" (Common.distinctList Subtype.codec) VanillaCreatureToken.subtypes
  power <- Fields.required "power" Common.natural VanillaCreatureToken.power
  toughness <- Fields.required "toughness" Common.natural VanillaCreatureToken.toughness
  pure VanillaCreatureToken.MkVanillaCreatureToken {VanillaCreatureToken.colors = colors, VanillaCreatureToken.subtypes = subtypes, VanillaCreatureToken.power = power, VanillaCreatureToken.toughness = toughness}
