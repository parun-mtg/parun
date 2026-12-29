{-# LANGUAGE Safe #-}

module Parun.Types.AttackLimitUnless where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackLimitScope as AttackLimitScope
import qualified Parun.Types.Condition as Condition

-- | A SIZE BOUND on how many creatures may be declared as attackers, the players
-- CR 802.3a scopes it to, and CR 508.1c's "unless" gate. The bound names no
-- creature, which is why the key is @limit@ rather than @affected@.

-- Parun.Types.LimitUnless's attacking half, split off it the moment `defenders`
-- gave this one a field the blocking half has no sentence for: CR 509.1b's bound
-- is already asked of one defending player's own declaration (CR 802.4b), so
-- there is nothing there for a scope to narrow.
data AttackLimitUnless = MkAttackLimitUnless
  { limit :: Natural.Natural,
    -- | CR 802.3a: Nothing is the bound on the whole declaration (Silent
    -- Arbiter), Just the bound on the creatures attacking what the scope names
    -- (Crawlspace's "can attack you", which its ruling has exclude that
    -- player's planeswalkers).
    defenders :: Maybe AttackLimitScope.AttackLimitScope,
    -- | Nothing is the unconditional restriction. Elided rather than written
    -- null.
    unless :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
