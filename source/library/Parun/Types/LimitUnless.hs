{-# LANGUAGE Safe #-}

module Parun.Types.LimitUnless where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Quantity as Quantity

-- | CR 509.1b: a bound on how many creatures may be declared as blockers, and its "unless" gate.
data LimitUnless = MkLimitUnless
  { -- | Read live, the declaring player as the defending one (CR 509.1a); negative or unknown is 0.
    limit :: Quantity.Quantity,
    -- | How a nonzero count of blockers must compare to the limit; none is always fine (CR 509.1c).
    comparison :: Comparison.Comparison,
    -- | Nothing bounds the whole declaration, Just the creatures blocking each attacker it matches.
    attackers :: Maybe Affected.Affected,
    -- | Nothing counts every blocker, Just those it matches (CR 805.10d: a teammate's may block).
    counting :: Maybe Affected.Affected,
    -- | Nothing is the unconditional restriction.
    unless :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
