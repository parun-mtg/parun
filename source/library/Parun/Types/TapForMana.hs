{-# LANGUAGE Safe #-}

module Parun.Types.TapForMana where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaRestriction as ManaRestriction

-- | CR 602.2: the player may tap matching permanents they don't control for mana (CR 106.12).
data TapForMana = MkTapForMana
  { -- | Which permanents, read only of ones the player doesn't control.
    permanents :: Filter.Filter Keyword.Keyword,
    -- | CR 106.6: what the mana may be spent on, beside the permanent's own restriction.
    restriction :: Maybe ManaRestriction.ManaRestriction
  }
  deriving (Eq, Ord, Show)
