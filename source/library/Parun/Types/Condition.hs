{-# LANGUAGE Safe #-}

module Parun.Types.Condition where

import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.NumberClass as NumberClass
import qualified Parun.Types.Quantity as Quantity

-- | A predicate over game STATE rather than over an event: a state trigger's
-- condition (CR 603.8), an intervening "if" (CR 603.4, 608.2a), a "for as long
-- as" duration (CR 611.2b), and an "as long as" clause on a static or
-- replacement ability (CR 611.3a, 614.1).
--
-- A duration ends a stored effect once, while an "as long as" clause gates one
-- re-derived every read.
--
-- A Count's Scope may name a slot (PlayerRef.InSlot), and a Condition stored
-- into a Parun.Types.Expiry.While outlives that slot's binding, so
-- Parun.Engine.Condition.bakeBound substitutes the seat or object as the
-- duration begins
-- (data/scenarios/expiry/cr-611-2b-it-ends-when-the-crown-moves-to-the-third-player.json,
-- data/scenarios/cr-611-2b-a-stored-duration-reads-its-target-s-controller-and-owner-after-resolution.json).
data Condition
  = -- | One comparison (Parun.Types.Compares).
    Compares Compares.Compares
  | -- | True when any of these is, CR 702.100a's "and/or"; `Any []` is False.
    Any [Condition]
  | -- | True when every one of these is; `All []` is True.
    All [Condition]
  | -- | CR 500.1: inside this phase or step of the scope's turns, its "you" the reader (CR 109.5).
    During DuringPhase.DuringPhase
  | -- | True when the quantity is a number of this kind: prime, say, or odd.
    IsNumber NumberClass.NumberClass Quantity.Quantity
  deriving (Eq, Ord, Show)
