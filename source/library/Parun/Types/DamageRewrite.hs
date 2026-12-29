{-# LANGUAGE Safe #-}

module Parun.Types.DamageRewrite where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CeilingSpan as CeilingSpan
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scaling as Scaling

-- | CR 614.1a / 615.1: how a replacement or prevention effect rewrites a damage
-- event.
--
-- CR 615.1a: the Prevent arms are prevention effects, a different KIND of
-- rewrite from the rest, and only they fire CR 615.13's triggers
-- (Parun.Engine.Replacement.prevents).
--
-- PreventAll cancels the event outright (CR 615.6); with Uses.Once beside it,
-- it is CR 615.8's "the next time".
--
-- PreventNext is CR 615.7's shield, its Natural the REMAINING amount, rewritten
-- in place on the row that carries it and dropped at 0. Not a counted arm of
-- Parun.Types.Uses, because CR 615.7 counts the amount of damage and not the
-- number of events. Engine-baked, never authored.
--
-- Scale is an amount: a multiple, a sum, or CR 614.1a's "instead" with one
-- (Scaling's Exactly), a Quantity read against the row's source as the event
-- would happen (Ojer Axonil, Deepest Might).
--
-- Redirect is CR 614.9's redirection effect: the event's RECIPIENT is replaced
-- and nothing else is. A RedirectDestination.Fixed destination is engine-baked
-- and never authored, which Parun.EffectLintSpec's engineOnlyOffends keeps so;
-- a RedirectDestination.ControllerOf is settled at the damage event, so a card
-- may print it (Harsh Judgment). RedirectMatching DESCRIBES the destination by
-- characteristic instead (Pariah).
--
-- RunEffects is CR 614.1a's "instead" with an ACTION (Kill-Suit Cultist), the
-- arm that forces the EFFECT parameter onto this type.
data DamageRewrite effect
  = PreventAll
  | -- | CR 122.1c: "if damage would be dealt to this permanent, prevent that
    -- damage and remove a shield counter from it". A prevention (CR 615.1a), so
    -- `prevents` admits it and CR 615.13's trigger sees it.
    --
    -- Not PreventAll with a rider: the removal is the rule's own, and this pair
    -- is minted rather than printed.
    --
    -- Prevents every simultaneous event for one counter, whatever the amount
    -- (docs/decisions/whether-one-shield-counter-covers-two-simultaneous-hits.md).
    PreventRemovingShieldCounter
  | -- | CR 615.1a / Rock Hydra: the row's own permanent pays one counter of
    -- this kind for each 1 damage prevented, and for damage that can't be
    -- prevented too (its ruling; CR 615.12). It counts damage, which has to
    -- be divided (Parun.Engine.Replacement.allocations;
    -- docs/decisions/whether-a-permanents-counters-are-divided-among-simultaneous-damage.md).
    PreventRemovingCounters (CounterKind.CounterKind Keyword.Keyword)
  | PreventNext Natural.Natural
  | -- | CR 615.10 / 615.8: a prevention that leaves this much of each
    -- applicable damage event standing and prevents the rest (Temple
    -- Altisaur; Forcefield, with Uses.Once beside it).
    --
    -- A FLOOR on what survives, so nothing is written back. A redirect (Pariah)
    -- landing a second event of one source on one recipient is the same event,
    -- so it shares the floor (Parun.Engine.Replacement.floorLeft).
    --
    -- Not Scale (Exactly n), which is no prevention (CR 615.1a) and would raise
    -- a SMALLER event to the number.
    PreventAllBut Natural.Natural
  | -- | CR 702.64a: a static prevention that stops this much of each applicable
    -- damage event and lets the rest through -- absorb N, and Urza's Armor. A
    -- CEILING on what is stopped, where PreventAllBut names what survives.
    --
    -- Not PreventNext with the same number: rule 702.64b renews the ceiling for
    -- each source and each time, so nothing is written back. Per source, per
    -- recipient and per batch, and a redirect (Pariah) landing a second event
    -- of one source on one recipient shares it
    -- (Parun.Engine.Replacement.ceilingLeft).
    --
    -- The CeilingSpan widens "per recipient" to the source's every recipient,
    -- divided as CR 615.7's countdown is
    -- (Parun.Engine.Replacement.allocations), proved by the scenario
    -- cover-of-winter-prevents-x-of-a-tramplers-damage-in-all-divided-by-you,
    -- over the damage as proposed:
    -- docs/decisions/whether-a-ceiling-divided-across-recipients-meets-damage-a-replacement-adds.md.
    PreventUpTo CeilingSpan.CeilingSpan Quantity.Quantity
  | -- | CR 615.1a / 107.1a: prevent half of each applicable damage event, rounded as printed.
    --
    -- Proved by the scenario
    -- gisela-blade-of-goldnight-halves-the-whole-when-pariah-lands-after-her-wurm-settled.
    PreventHalf Rounding.Rounding
  | Scale Scaling.Scaling
  | Redirect (RedirectDestination.RedirectDestination Recipient.Recipient)
  | -- | CR 614.9's redirection with a REMAINING amount, PreventNext's counted twin
    -- -- Harm's Way's "the next 2 damage ... is dealt to any target instead".
    -- The Natural is rewritten in place as it is spent and the row dropped at 0,
    -- CR 615.7's shape borrowed onto a rule-614 rewrite (that rule governs only
    -- preventions; the redirect's countdown rests on Harm's Way's rulings). A
    -- redirect, not a prevention (CR 615.1a), so `prevents` refuses it as it
    -- does Redirect. Engine-baked for PreventNext's reason.
    RedirectNext Natural.Natural (RedirectDestination.RedirectDestination Recipient.Recipient)
  | -- | CR 614.9's redirection with a PRINTED destination: the damage is dealt
    -- instead to the one permanent on the battlefield this Filter describes, in
    -- practice Filter.IsHostOfSource or Filter.IsSource.
    --
    -- The destination is the UNIQUE match: a filter admitting none or several
    -- redirects nowhere (Parun.Engine.Replacement.printedDestination).
    --
    -- Unprinted: a static redirection to a PLAYER, whom a Filter cannot
    -- describe, other than Redirect's ControllerOf (Harsh Judgment, Treacherous
    -- Link). Those printed are one-shot resolutions, baked into Redirect by
    -- Effect.RedirectDamage (Scryfall `o:/dealt to you instead/`, 2026-08-28).
    RedirectMatching (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1a / Kill-Suit Cultist: the damage does not happen and these
    -- effects run instead, in printed order.
    --
    -- QUEUED (Parun.Types.PendingReplacementEffect): the module that applies a
    -- replacement is below the one that can run a card's effects.
    --
    -- The second sequence is the "If you can't" after them (Nefarious Lich),
    -- run INSTEAD of the first where it cannot be carried out in full (CR
    -- 118.3, 118.12;
    -- docs/decisions/whether-a-replacements-if-you-cant-instruction-is-carried-out-in-part.md).
    -- Empty for a rewrite printing no such sentence.
    RunEffects (Seq.Seq effect) (Seq.Seq effect)
  | -- | CR 614.1a / Illusionary Mask: the row's own face-down permanent is turned
    -- face up first, and the damage then happens to or from it all the same.
    -- Minted from Parun.Types.FaceDownState's `turnsUpBefore`, never printed.
    TurnFaceUp
  | -- | CR 614.1a: the event still happens, and the row's source also deals that
    -- much to the damage source's controller (Eye for an Eye). Engine-baked.
    AlsoToSourceController
  | -- | CR 614.1a / 701.69a: the event still happens, and the row's own
    -- permanent's marked damage is healed first (Wolverine, Fierce Fighter).
    HealSourceFirst
  deriving (Eq, Ord, Show)
