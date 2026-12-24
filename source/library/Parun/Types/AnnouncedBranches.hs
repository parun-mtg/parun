{-# LANGUAGE Safe #-}

module Parun.Types.AnnouncedBranches where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Response as Response

-- | CR 608.2d: the answers to one either-or group, made once for all its
-- branches (Parun.Engine.Resolve.chosenBranch).
data AnnouncedBranches = MkAnnouncedBranches
  { -- | Whether an announcement also takes its branch's own "may" or cost.
    committing :: Bool,
    -- | The branches each player's announcement takes.
    branches :: Map.Map PlayerId.PlayerId (Set.Set ClauseIndex.ClauseIndex),
    -- | CR 101.4: the answers the players gave, with those announcements, to
    -- what each branch asks of them, for it to be performed from
    -- (Parun.Engine.Replay.replaying).
    ahead :: Map.Map ClauseIndex.ClauseIndex [Response.Response]
  }
  deriving (Eq, Ord, Show)
