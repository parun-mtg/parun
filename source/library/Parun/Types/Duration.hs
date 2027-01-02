{-# LANGUAGE Safe #-}

module Parun.Types.Duration where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.WhileLimit as WhileLimit

-- | CR 611.2: how long a stored continuous effect lasts, as the card says it.
-- The game stores Parun.Types.Expiry instead, which Parun.Engine.Expiry.arm
-- makes of it. A static ability's effect carries no Duration but
-- StaticAbility.lingers.
data Duration
  = UntilEndOfTurn -- CR 514.2
  | Indefinite -- CR 611.2a: "lasts until the end of the game" (Magical Hack)
  | -- | Alchemy's "perpetually": Indefinite, but following its objects across CR 400.7.
    Perpetual
  | -- | CR 611.2a / 109.5: "until your next turn", or the next turn of the player named.
    UntilNextTurnOf PlayerRef.PlayerRef
  | -- | CR 611.2a: until that step of a named player's turn next begins, or next ends (CR 500.5).
    UntilNextStepOf NextStepOf.NextStepOf
  | -- | CR 611.2a: "until the end of your next turn", as that turn's cleanup step ends it (CR 514).
    UntilEndOfYourNextTurn
  | -- | CR 611.2a: "this turn and next turn": the next turn ends it, whoever takes it.
    UntilEndOfNextTurn
  | -- | CR 611.2a: "until the end of their next turn", the seat sampled once, as it begins.
    --
    -- A reference naming several seats, or Candidate outside the fold
    -- Parun.Engine.Expiry.perSeat serves, arms nothing
    -- (Parun.Engine.Expiry.seatOf).
    UntilEndOfNextTurnOf PlayerRef.PlayerRef
  | -- | CR 611.2a: only during that player's next turn, step or phase, and not before it.
    --
    -- The seat is sampled once, as it begins; Candidate arms one window per
    -- member of a fold (Parun.Engine.Expiry.perSeat).
    DuringNextOf NextWindowOf.NextWindowOf
  | -- | CR 611.2a / 109.5: "during your next turn", and not before it.
    DuringYourNextTurn
  | -- | CR 611.2a / 500.7: "during that turn", the extra turn this resolution made.
    --
    -- Named by its ExtraTurn.createdAt, since a later-created extra turn is
    -- taken first.
    DuringThatExtraTurn
  | -- | CR 611.2a / 500.8: "during that combat phase", the one this resolution added after this.
    DuringThatCombatPhase PhaseAnchor.PhaseAnchor
  | -- | CR 611.2b: "for as long as ...", which may never start; the limit is any other end.
    ForAsLongAs Condition.Condition WhileLimit.WhileLimit
  | -- | CR 500.5a / 511.2: ends with the combat phase, after its end of combat step.
    --
    -- Names no phase: every producer arms it during combat, so the first to end
    -- is the one meant.
    UntilEndOfCombat
  | -- | CR 500.5a / 611.2a: "until end of combat on your next turn".
    UntilEndOfCombatOnYourNextTurn
  | -- | CR 611.2a: until a player pays, by CR 116.2c's special action, or an event stated beside it.
    --
    -- On a delayed trigger this is no stated duration (CR 603.7b), so the
    -- ability still fires once (Parun.Engine.Expiry.usesLeft).
    UntilPaid UntilPaid.UntilPaid
  | -- | CR 611.2a: "the next ...", until used or as limited; the slot binds the spell using it up.
    UntilUsed (Maybe SlotName.SlotName) WhileLimit.WhileLimit
  | -- | CR 611.2a: "until" this event happens, or as limited.
    UntilEvent DurationEvent.DurationEvent WhileLimit.WhileLimit
  deriving (Eq, Ord, Show)
