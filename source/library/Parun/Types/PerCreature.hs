{-# LANGUAGE Safe #-}

module Parun.Types.PerCreature where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 508.1h / 509.1d: one taxed creature's share of a cost to attack
-- (Parun.Types.AttackCost) or to block (Parun.Types.BlockCost), totalled over
-- the whole declaration.
data PerCreature
  = -- | CR 508.1h / 509.1d: a whole cost, since a share may be a sacrifice and no mana.
    --
    -- A share whose mana is Nothing is unpayable (CR 118.6), and
    -- Parun.Engine.Cost.payToll refuses the whole toll rather than reading {0}.
    -- No printing writes one.
    Fixed (Cost.Cost Keyword.Keyword)
  | -- | CR 107.4b: that many generic mana, counted as CR 508.1h or CR 509.1d determines the total.
    --
    -- Read live; CR 508.1h's and CR 509.1d's lock-in belongs to
    -- Parun.Engine.Combat.declareAttackers and declareBlockers, which bind the
    -- total once.
    Counted Quantity.Quantity
  deriving (Eq, Ord, Show)
