{-# LANGUAGE Safe #-}

module Parun.Types.PrintingArt where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.SetArt as SetArt

-- | Who drew each printing MTGJSON has, the pool's or not, as
-- data/printing-art.json holds it.
data PrintingArt = MkPrintingArt
  { -- | The artists each credit names, which SetArt.artists points into.
    credits :: Seq.Seq (Set.Set Text.Text),
    -- | By set code, as PrintingTable.printings is.
    sets :: Map.Map Text.Text SetArt.SetArt
  }
  deriving (Eq, Show)

empty :: PrintingArt
empty = MkPrintingArt {credits = Seq.empty, sets = Map.empty}
