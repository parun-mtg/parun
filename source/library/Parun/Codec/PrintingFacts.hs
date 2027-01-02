{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingFacts where

import qualified Data.Set as Set
import qualified Parun.Codec.PrintingBorder as PrintingBorder.Codec
import qualified Parun.Codec.PrintingMark as PrintingMark
import qualified Parun.Codec.Rarity as Rarity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingFacts as PrintingFacts

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PrintingFacts.PrintingFacts
codec =
  Fields.object $
    PrintingFacts.MkPrintingFacts
      <$> Fields.required "rarity" Rarity.codec PrintingFacts.rarity
      <*> Fields.defaulted "border" PrintingBorder.MkBlack PrintingBorder.Codec.codec PrintingFacts.border
      <*> Fields.defaulted "watermark" Nothing (Common.maybe Common.text) PrintingFacts.watermark
      <*> Fields.defaulted "marks" Set.empty (Common.set PrintingMark.codec) PrintingFacts.marks
      <*> Fields.defaulted "originally" Set.empty (Common.set Common.text) PrintingFacts.originally
      <*> Fields.defaulted "releases" 0 Common.natural PrintingFacts.releases
      <*> Fields.defaulted "year" Nothing (Common.maybe Common.natural) PrintingFacts.year
      <*> Fields.defaulted "artists" [] (Common.list (Common.set Common.text)) PrintingFacts.artists
      <*> Fields.defaulted "illustrations" [] (Common.list Common.natural) PrintingFacts.illustrations
