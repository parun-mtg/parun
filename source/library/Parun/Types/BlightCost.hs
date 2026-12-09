{-# LANGUAGE Safe #-}

module Parun.Types.BlightCost where

import qualified Parun.Types.CostAmount as CostAmount

-- | The payload of Parun.Types.CostComponent's Blight arm: put this many
-- -1\/-1 counters on a creature the payer controls (CR 701.68a's procedure),
-- as the keyword action or as a plain counter cost.
data BlightCost = MkBlightCost
  { -- | CR 107.3a: Soul Immolation's "blight X" is Announced X.
    amount :: CostAmount.CostAmount,
    -- | CR 701.68a: True for "blight N", which CR 701.68c\/d and "if this
    -- spell's additional cost was paid" read; False for Hatchet Bully's "Put a
    -- -1\/-1 counter on a creature you control", the same counters on the same
    -- candidates (CR 118.1) that no blight reader sees.
    keywordAction :: Bool
  }
  deriving (Eq, Ord, Show)
