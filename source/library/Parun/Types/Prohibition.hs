{-# LANGUAGE Safe #-}

module Parun.Types.Prohibition where

import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.Zone as Zone

-- | What a stored per-object prohibition forbids: one CR 101.2 "can't" that a
-- resolution puts on the objects it names (CR 611.2a). The classification
-- Parun.Engine.RestrictedCreatures.prohibited is asked by; each reader asks for one.
data Prohibition
  = -- | Its activated abilities can't be activated (CR 602.5).
    Activate
  | -- | It can't block (CR 509.1b).
    Block
  | -- | Counters can't be put on it (CR 122.6).
    Counters
  | -- | It can't enter the battlefield from this zone (CR 101.2, 400.4a) -- Bad
    -- Wolf Bay's "cards can't enter from exile this turn".
    EnterFrom Zone.Zone
  | -- | It can't phase that way (CR 101.2, 702.26b, 702.26c).
    Phase PhaseDirection.PhaseDirection
  | -- | It can't be regenerated (CR 701.19c).
    Regenerate
  | -- | It can't be sacrificed (CR 701.21a).
    Sacrifice
  | -- | It can't become tapped except by being declared as an attacker (CR
    -- 101.2, 508.1f, 701.26a).
    TapExceptAttacking
  | -- | It doesn't untap in the scope given (CR 502.3, 701.26b).
    Untap UntapScope.UntapScope
  deriving (Eq, Ord, Show)
