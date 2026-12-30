{-# LANGUAGE Safe #-}

module Parun.Types.PlaysLand where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | CR 305.1: whose land play fires the ability, the zone it is played from, and which land.
data PlaysLand = MkPlaysLand
  { player :: PlayerRelation.PlayerRelation,
    -- | Nothing for a play from any zone.
    from :: Maybe Zone.Zone,
    -- | Read against the land as it arrived (CR 400.7i).
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 607.2h: whether it must have been played under the bearer's own permission ("this way").
    thisWay :: Bool
  }
  deriving (Eq, Ord, Show)
