{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedTexts where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintedTexts as PrintedTexts

-- | A bare object keyed by the record's field names,
-- data/printed-texts.json.
codec :: Codec.Codec PrintedTexts.PrintedTexts
codec =
  Fields.object $
    PrintedTexts.MkPrintedTexts
      <$> Fields.required "date" Common.text PrintedTexts.date
      <*> Fields.required "printings" (Common.textMap id Right (Common.textMap id Right (Common.list (Common.maybe Common.natural)))) PrintedTexts.printings
      <*> Fields.required "texts" (Common.seq Common.text) PrintedTexts.texts
