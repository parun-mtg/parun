{-# LANGUAGE Safe #-}

module Parun.Types.CausingEntry where

import qualified Parun.Types.EntryBearer as EntryBearer
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 603.6a: "[a permanent] entering causes a triggered ability [of that
-- permanent] to trigger" (Parun.Types.WatchedAbility).
data CausingEntry = MkCausingEntry
  { -- | Which entering permanent, read as it entered.
    entrant :: Filter.Filter Keyword.Keyword,
    bearer :: EntryBearer.EntryBearer
  }
  deriving (Eq, Ord, Show)
