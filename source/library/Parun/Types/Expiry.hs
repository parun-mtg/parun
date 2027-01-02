{-# LANGUAGE Safe #-}

module Parun.Types.Expiry where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Held as Held
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit

-- | CR 611.2: how long a stored effect lasts, as the game remembers it, with
-- every seat concrete. Never in card JSON, only Parun.Engine.Expiry.arm making
-- one, but it has a runtime codec, since a CR 603.7b delayed ability can state
-- a duration.
--
-- Apart from the printed Parun.Types.Duration so that a printed arm cannot leak
-- into a stored effect, where it would match no sweep and last forever.
data Expiry
  = -- | CR 514.2: ends during the cleanup step, as "until end of turn" and "this turn" effects do.
    AtCleanup
  | -- | CR 611.2a: "lasts until the end of the game". No sweep ends it.
    Never
  | -- | Alchemy's "perpetually", with the group it began in: Never, re-anchored across CR 400.7.
    Perpetual EventGroup.EventGroup
  | -- | CR 611.2b: "for as long as ..."; once the condition stops holding, it is gone for good.
    --
    -- The condition is baked at arming (Parun.Engine.Condition.bakeBound),
    -- since the sweep that re-reads it has no resolution to read a slot off.
    While While.While
  | -- | CR 611.2a: Duration.UntilNextTurnOf for this player: ends as that player's turn begins.
    AtTurnOf PlayerId.PlayerId
  | -- | CR 611.2a / 500.5: ends as that step of any of these players' turns next begins or ends.
    --
    -- Swept before anything triggered then is put on the stack (CR 117.3a).
    AtStepOf StepOfSeats.StepOfSeats
  | -- | CR 611.2a: AtStepOf for whoever controls the permanent as the step begins.
    AtStepOfControllerOf StepOfControllerOf.StepOfControllerOf
  | -- | CR 611.2a: ends with this player's next turn, or with no player as the next turn ends.
    --
    -- Carries the turn it began on, so that one beginning during that player's
    -- own turn does not mistake it for their next one.
    AtEndOfTurnOf AfterTurn.AfterTurn
  | -- | CR 611.2a: a window, doing nothing until that player's next turn and ending with it.
    --
    -- A reader must ask Parun.Engine.Expiry.begun and not only whether it has
    -- ended. Only some carriers do, so Parun.EffectLintSpec's windowOffends
    -- refuses a card writing one elsewhere.
    DuringTurnOf AfterTurn.AfterTurn
  | -- | CR 611.2a: a window (Parun.Engine.Expiry.begun) open during this player's untap step.
    DuringUntapStepOf PlayerId.PlayerId
  | -- | CR 611.2a: DuringTurnOf with its seat not yet known: this object's controller's next turn.
    --
    -- Open on any later turn while the object's current controller is active,
    -- pinned once such a turn's declare attackers step ends, and ended with a
    -- turn that had none.
    DuringTurnOfControllerOf AfterObjectTurn.AfterObjectTurn
  | -- | CR 611.2a / 506.1: the next combat phase of this object's controller, inert until pinned.
    DuringCombatPhaseOfControllerOf ObjectId.ObjectId
  | -- | CR 611.2a / 500.7: a window, the extra turn with this ExtraTurn.createdAt.
    --
    -- Meaningful only on a carrier that asks Parun.Engine.Expiry.begun.
    DuringExtraTurn Timestamp.Timestamp
  | -- | CR 611.2a / 500.8: the added combat phase with this many behind it in the turn's schedule.
    --
    -- Inert until Parun.Engine.Expiry.reachCombatPhase pins it to AtEndOf as
    -- that phase begins.
    DuringAddedCombatPhase Natural.Natural
  | -- | CR 500.5 / 500.5a: ends with this window by equality: a step's end is not its phase's.
    AtEndOf PhaseSelector.PhaseSelector
  | -- | CR 500.5a / 611.2a: Duration.UntilEndOfCombatOnYourNextTurn, stored.
    AtEndOfCombatOn AfterTurn.AfterTurn
  | -- | CR 611.2a / 116.2c: ends when a player pays this cost. No sweep ends it.
    --
    -- Apart from Never because Parun.Engine.EndEffect finds the effects one
    -- payment ends by this arm plus the source. The seat is CR 109.5's "you",
    -- baked at arming: the source's controller may have changed.
    WhenPaid PaidExpiry.PaidExpiry
  | -- | CR 611.2a: ends once the effect it carries is used, or as limited; the slot is UntilUsed's.
    WhenUsed (Maybe SlotName.SlotName) WhileLimit.WhileLimit
  | -- | CR 611.2a: Duration.UntilEvent, stored: ends when its event happens, never to resume.
    OnEvent EventExpiry.EventExpiry
  | -- | CR 611.2b: one that ends at cleanup, kept from ending there while a permanent remains tapped.
    Held (Held.Held Expiry)
  deriving (Eq, Ord, Show)
