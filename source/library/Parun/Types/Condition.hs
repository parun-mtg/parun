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
-- A duration ENDS a stored effect once, while an "as long as" clause gates one
-- re-derived every read.
--
-- A Count's Scope may name a slot (PlayerRef.InSlot), and a Condition stored
-- into a Parun.Types.Expiry.While outlives that slot's binding, so
-- Parun.Engine.Condition.bakeBound substitutes the seat (or, for an object's
-- controller or owner, the object) as the duration begins. Parun.ExpirySpec's
-- Garland, Royal Kidnapper group proves the seat half, and the Synthetic
-- Borrowed Vigil scenario the object half.
data Condition
  = -- | One comparison, whose three parts are Parun.Types.Compares -- see there
    -- for why both sides are a full Quantity.
    Compares Compares.Compares
  | -- | True when ANY of these is -- CR 702.100a's "power is greater ... and/or
    -- toughness is greater", which is two comparisons of two different
    -- characteristics and so cannot be folded into one Compares.
    --
    -- Filter's Or, transplanted: a flat sibling arm rather than a wrapper type,
    -- so it nests. `Any []` is False, which is the fold's unit and not a
    -- trivial-truth arm -- `All []` below spells that.
    Any [Condition]
  | -- | True when EVERY one of these is: Nissa, Steward of Elements' "a
    -- creature card with mana value less than or equal to ...". `All []` is
    -- True.
    --
    -- There is no Not: "it's not your turn" is Quantity.IsActivePlayer at 0.
    All [Condition]
  | -- | True while the turn is inside this phase or step of the turns its scope
    -- names, "your" being the reader's perspective (CR 500.1, CR 109.5).
    During DuringPhase.DuringPhase
  | -- | True when the quantity is a number of this kind: Zimone,
    -- All-Questioning's "a prime number of lands", Chaos Moon's "if the number
    -- is odd".
    IsNumber NumberClass.NumberClass Quantity.Quantity
  deriving (Eq, Ord, Show)
