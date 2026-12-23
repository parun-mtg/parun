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

-- | How long a stored continuous effect lasts, as the CARD says it (CR 611.2).
-- PRINTED data: this is what appears in card JSON. The game stores
-- Parun.Types.Expiry instead, and Parun.Engine.Expiry.arm is the one-way door between
-- them. A static ability's effect normally carries no Duration -- it lasts
-- while its source and ability do, which is "while re-derived from the
-- battlefield" -- and the one exception is StaticAbility.lingers, the clause
-- that gives such an effect a duration to keep running out AFTER its permanent
-- has gone.
data Duration
  = UntilEndOfTurn -- CR 514.2
  | Indefinite -- CR 611.2a: "lasts until the end of the game" (Magical Hack)
  | -- | Alchemy's "perpetually" (Pearl Collector): Indefinite's lifetime, plus
    -- following its objects across CR 400.7's new object.
    Perpetual
  | -- | CR 611.2a / 109.5: "until your next turn" (Hag of Inner Weakness), "until
    -- that player's next turn" (Teferi's Reproach).
    UntilNextTurnOf PlayerRef.PlayerRef
  | -- | CR 611.2a: "until the beginning of your next upkeep" (Grinning Totem),
    -- "until its controller's next untap step" (Orcish Farmer), "until the next
    -- end step" (Niko, Light of Hope): ends as that step of a named player's turn
    -- next begins, or, "until the end of your next upkeep" (Halfdane), as it next
    -- ends (CR 500.5). Parun.Engine.Expiry.arm reads the seats.
    UntilNextStepOf NextStepOf.NextStepOf
  | -- | CR 611.2a: "until the end of your next turn" (Soulfire Eruption), which
    -- ends a whole turn later than the arm above: as that turn ENDS, in its
    -- cleanup step (CR 514), rather than as it begins. Both "your"s are resolved
    -- the same way, by Parun.Engine.Expiry.arm.
    UntilEndOfYourNextTurn
  | -- | CR 611.2a: "this turn and next turn" (Peace Talks): the arm above's end
    -- with no seat, so the next turn ends it whoever takes it.
    UntilEndOfNextTurn
  | -- | CR 611.2a: "until the end of their next turn" (Suspend Aggression), where
    -- the seat is named by a reference rather than being CR 109.5's "you".
    --
    -- The arm above's window with the seat spelled out, and never derivable from
    -- it: CR 109.5 fixes that one to the effect's controller, and the exiled
    -- card Suspend Aggression hands back belongs to whoever owned it.
    -- Parun.Engine.Expiry.arm samples the reference ONCE, as the duration begins,
    -- so the stored Parun.Types.AfterTurn holds a seat and not a reference.
    --
    -- A reference naming several seats, or Candidate outside the fold
    -- Parun.Engine.Expiry.perSeat serves, names no one turn and arms nothing
    -- (Parun.Engine.Expiry.seatOf).
    UntilEndOfNextTurnOf PlayerRef.PlayerRef
  | -- | CR 611.2a: "during that player's next turn" (Wall of Dust), "next untap
    -- step" (Exhaustion) or "next combat phase" (Sizzling Soloist) -- a WINDOW,
    -- where every arm above states only an end. The effect applies during that
    -- one window and not before it, so the seat's intervening exposure is
    -- exactly what tells the turn's from UntilEndOfNextTurnOf above.
    --
    -- The seat is a reference, as that arm's is, and is sampled the same way and
    -- at the same moment (Parun.Engine.Expiry.arm, Parun.Engine.Expiry.seatOf).
    -- Candidate is "that player" of a fold -- Sphinx's Decree's "each opponent
    -- can't cast instant or sorcery spells during that player's next turn" --
    -- and arms one window per member (Parun.Engine.Expiry.perSeat).
    DuringNextOf NextWindowOf.NextWindowOf
  | -- | CR 611.2a: "during your next turn" (Galvanic Relay) -- the arm above's
    -- window with the seat taken from CR 109.5's "you" instead of sampled from a
    -- reference.
    DuringYourNextTurn
  | -- | CR 611.2a / 500.7: "during that turn", the extra turn the same resolution
    -- created (Alchemist's Gambit) -- named by its ExtraTurn.createdAt, as
    -- Onset.FromThatExtraTurn names it, since a later-created extra turn is
    -- taken first.
    DuringThatExtraTurn
  | -- | CR 611.2a / 500.8: "during that combat phase", the combat phase the
    -- same resolution added after this anchor (Bumi, Unleashed), stored as
    -- Expiry.DuringAddedCombatPhase.
    DuringThatCombatPhase PhaseAnchor.PhaseAnchor
  | -- | CR 611.2b: "for as long as ...". The duration has a BEGINNING as well as
    -- an end -- "if the 'for as long as' duration never starts, the effect does
    -- nothing" -- which is why Parun.Engine.Expiry.arm returns a Maybe. The
    -- limit is any other end it states (Temporal Aperture's "until end of turn").
    ForAsLongAs Condition.Condition WhileLimit.WhileLimit
  | -- | CR 500.5a / 511.2: expires at the end of the combat PHASE, not at the
    -- beginning of the end of combat step. Jade Statue's animation.
    --
    -- Nullary, and the only CR 500.5 WINDOW a card can print: the stored
    -- Parun.Types.Expiry it arms to can name any window that rule can end, but no
    -- card in the pool prints the others (#353).
    --
    -- WHICH combat phase is not carried. CR 500.8 permits more than one in a
    -- turn, and the sweep ends this effect at the first whose end it sees; every
    -- producer arms it during combat, so that is the phase the effect was
    -- created in. The one printed duration armed outside combat names its turn,
    -- and is the arm below.
    UntilEndOfCombat
  | -- | CR 500.5a / 611.2a: "until end of combat on your next turn" (Brazen
    -- Cannonade), stored as Expiry.AtEndOfCombatOn.
    UntilEndOfCombatOnYourNextTurn
  | -- | CR 611.2a: "You may pay {U} to end this effect", the clause every Licid
    -- prints. The duration a spell or ability states need not be a window of the
    -- turn at all -- this one ends when a player takes CR 116.2c's special
    -- action, which Parun.Types.Action's EndEffect carries and
    -- Parun.Engine.EndEffect performs.
    --
    -- The COST rides here because CR 116.2c fixes neither price nor timing: "for
    -- as long as the effect allows it", and the effect is this. All twelve Licids
    -- say one mana symbol, but the field is a whole Parun.Types.Cost --
    -- SpecialAction.IgnoreThisUntilEndOfTurn's shape one rule over, so the two
    -- pay-to-take actions are paid through one Parun.Engine.Cost call.
    --
    -- On a delayed trigger this is no stated duration (CR 603.7b): Nafs Asp's
    -- ability still fires once, and the offer goes with it
    -- (Parun.Engine.Expiry.firesOnce).
    --
    -- No sweep of Parun.Engine.Expiry ends it: the stored counterpart
    -- (Expiry.WhenPaid) is what the special action looks for, and nothing about
    -- the turn's structure ends it. Indefinite is therefore the WRONG arm for a
    -- Licid even though both outlast every window -- an Expiry.Never cannot be
    -- keyed on, so the performer could not find the effects the payment ends.
    UntilPaid UntilPaid.UntilPaid
  | -- | CR 611.2a / Quicken: "the next ... you ... this turn", stored as
    -- Expiry.WhenUsed. The slot, when present, is Savage Summoning's "that
    -- spell": the spell whose cast uses the effect up, bound into the other rows
    -- the same source installed (Parun.Engine.Cast.bindUser).
    UntilUsed (Maybe SlotName.SlotName)
  | -- | CR 611.2a: "until" an event -- "this creature is turned face down"
    -- (Vesuvan Shapeshifter), "a player casts a creature spell" (Soul
    -- Sculptor) -- stored as Expiry.OnEvent.
    UntilEvent DurationEvent.DurationEvent
  deriving (Eq, Ord, Show)
