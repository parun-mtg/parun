{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingEntry where

import qualified Data.Set as Set
import qualified Parun.Codec.PrintingBorder as PrintingBorder.Codec
import qualified Parun.Codec.PrintingMark as PrintingMark
import qualified Parun.Codec.Rarity as Rarity.Codec
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.Rarity as Rarity

-- | An object of the card and whatever else isn't the usual: its rarity unless
-- common, its border unless black, an Attraction's lights, a watermark, marks,
-- a year other than its set's, and artists and illustrations. What is left out
-- keeps the table quicker to read and the web client's download small.
codec :: Codec.Codec PrintingEntry.PrintingEntry
codec =
  Fields.object $
    PrintingEntry.MkPrintingEntry
      <$> Fields.required "card" Common.text PrintingEntry.card
      <*> Fields.defaulted "rarity" Rarity.MkCommon Rarity.Codec.codec PrintingEntry.rarity
      <*> Fields.defaulted "lights" Set.empty (Common.set Common.natural) PrintingEntry.lights
      <*> Fields.defaulted "border" PrintingBorder.MkBlack PrintingBorder.Codec.codec PrintingEntry.border
      <*> Fields.defaulted "watermark" Nothing (Common.maybe Common.text) PrintingEntry.watermark
      <*> Fields.defaulted "marks" Set.empty PrintingMark.letters PrintingEntry.marks
      <*> Fields.defaulted "year" Nothing (Common.maybe Common.natural) PrintingEntry.year
      <*> Fields.defaulted "artists" [] (Common.list Common.natural) PrintingEntry.artists
      <*> Fields.defaulted "illustrations" [] (Common.list Common.natural) PrintingEntry.illustrations
