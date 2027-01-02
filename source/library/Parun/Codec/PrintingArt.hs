{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingArt where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.SetArt as SetArt
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintingArt as PrintingArt

-- | data/printing-art.json.
codec :: Codec.Codec PrintingArt.PrintingArt
codec =
  Fields.object $
    PrintingArt.MkPrintingArt
      <$> Fields.required "credits" creditsCodec PrintingArt.credits
      <*> Fields.required "sets" (Common.textMap id Right SetArt.codec) PrintingArt.sets

-- | The artists of each credit.
creditsCodec :: Codec.Codec (Seq.Seq (Set.Set Text.Text))
creditsCodec = Common.seq (Common.set Common.text)
