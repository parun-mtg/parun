{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingTable where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Codec.PrintingEntry as PrintingEntry
import qualified Parun.Codec.SetEntry as SetEntry
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.PrintingEntry as PrintingEntry.Type
import qualified Parun.Types.PrintingTable as PrintingTable

-- | A bare object keyed by the record's field names, data/printings.json, whose art is in another file.
codec :: Codec.Codec PrintingTable.PrintingTable
codec =
  Fields.object $
    PrintingTable.MkPrintingTable
      <$> Fields.required "date" Common.text PrintingTable.date
      <*> Fields.required "printings" (Common.textMap id Right setCodec) PrintingTable.printings
      <*> Fields.defaulted "sets" Map.empty (Common.textMap id Right SetEntry.codec) PrintingTable.sets
      <*> pure PrintingArt.empty

-- | One set's printings, by collector number.
setCodec :: Codec.Codec (Map.Map Text.Text PrintingEntry.Type.PrintingEntry)
setCodec = Common.textMap id Right PrintingEntry.codec
