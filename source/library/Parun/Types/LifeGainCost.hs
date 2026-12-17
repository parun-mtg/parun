{-# LANGUAGE Safe #-}

module Parun.Types.LifeGainCost where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The payload of Parun.Types.CostComponent's PlayersGainLife arm: who gains
-- the life, and how much each gains.
data LifeGainCost = MkLifeGainCost
  { -- | CR 119.3: the life each gainer gains.
    amount :: Natural.Natural,
    -- | CR 109.5 / 102.1: the players, relative to the payer, the gainers come from.
    gainers :: PlayerRelation.PlayerRelation,
    -- | One of them the payer chooses (Wall of Shards), or each of them
    -- (Reverent Silence).
    quantifier :: GroupQuantifier.GroupQuantifier
  }
  deriving (Eq, Ord, Show)
