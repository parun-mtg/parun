{-# LANGUAGE Safe #-}

module Parun.Types.BoosterLayout where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural

-- | One way a set's booster is made up.
data BoosterLayout = MkBoosterLayout
  { -- | How often it comes, against the set's other layouts.
    weight :: Natural.Natural,
    -- | How many cards it holds of each sheet, by the sheet's name.
    contents :: Map.Map Text.Text Natural.Natural
  }
  deriving (Eq, Show)
