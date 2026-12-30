{-# LANGUAGE Safe #-}

module Parun.Types.BlockPermission where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Quantity as Quantity

-- | CR 509.1a: one printed BLOCKING PERMISSION -- an effect saying a creature
-- can block more creatures than the rule's one. CR 613.11 puts it after the
-- layer system.
--
-- NOT an arm of Parun.Types.CombatRestriction: CR 509.1b takes the TIGHTEST of
-- several bounds, where these ADD.
--
-- Gathered LIVE from the battlefield (and a vanguard's from the command zone,
-- CR 902.7) on every read. Parun.Engine.BlockPermission is the only rules
-- module that interprets it.
data BlockPermission = MkBlockPermission
  { -- | Which creatures may block the extra creatures.
    affected :: Affected.Affected,
    -- | CR 509.1a: how many creatures it adds BEYOND one; Nothing is any number at all.
    --
    -- Re-read on every look against the permission's SOURCE.
    additional :: Maybe Quantity.Quantity,
    -- | CR 611.3a's "as long as"; Nothing is the ungated permission.
    --
    -- One that holds grants the permission, the opposite of
    -- Parun.Types.CombatRestriction's "unless". Its "you" is the controller of
    -- the permanent printing it (CR 109.5).
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
