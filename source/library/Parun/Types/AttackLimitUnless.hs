{-# LANGUAGE Safe #-}

module Parun.Types.AttackLimitUnless where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackLimitScope as AttackLimitScope
import qualified Parun.Types.Condition as Condition

-- | A SIZE BOUND on how many creatures may be declared as attackers, the
-- players CR 802.3a scopes it to, and CR 508.1c's "unless" gate.
data AttackLimitUnless = MkAttackLimitUnless
  { limit :: Natural.Natural,
    -- | CR 802.3a: counts only creatures attacking what this names; Nothing, the whole declaration.
    defenders :: Maybe AttackLimitScope.AttackLimitScope,
    -- | Nothing is the unconditional restriction.
    unless :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
