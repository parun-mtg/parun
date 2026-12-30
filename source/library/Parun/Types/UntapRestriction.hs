{-# LANGUAGE Safe #-}

module Parun.Types.UntapRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.UntapHold as UntapHold

-- | CR 502.3 / CR 101.2: one printed rule about the untap step's untaps: a
-- subject and what holds it back, a Parun.Types.UntapHold ("doesn't untap
-- during its controller's untap step", an elective hold, a cap, a chosen card
-- type, an untap in another player's step), with the "as long as" it applies
-- under (CR 611.3a).
--
-- Outside the layer system for Parun.Types.ObjectRestriction's reason (CR
-- 613.11, 101.2a).
--
-- An untap the untap step does not perform (Effect.Untap, CR 701.26b) is not
-- touched, but for UntapHold.Never.
--
-- Gathered LIVE from the battlefield and the command zone (CR 114.4) at the
-- untap step and never captured, the posture every sibling carrier takes: a
-- Tsabo's Web that left lifts its prohibition with nothing to unwind.
--
-- THE STATIC HALF ONLY: a one-shot "doesn't untap during its controller's NEXT
-- untap step" is Object.doesNotUntapFor, CR 508.1g's exert payment is
-- Object.exertedBy, and a resolution's stored row is
-- Parun.Types.ActiveObjectProhibition.
--
-- Parun.Engine.UntapRestriction is the only rules module that may
-- interpret it.
data UntapRestriction = MkUntapRestriction
  { -- | Which permanents it holds back, or counts under a cap. An Affected, not
    -- a bare ObjectId, so the set is re-derived every untap step -- CR 611.3a's
    -- static effect is not locked in, which is what Tsabo's Web's set shows as lands
    -- enter and leave.
    affected :: Affected.Affected,
    -- | Whether an effect forbids the untap, caps it, or leaves it to the
    -- active player.
    hold :: UntapHold.UntapHold,
    -- | CR 611.3a: the condition the restriction applies under, read at each
    -- untap step; Nothing where it always does.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
