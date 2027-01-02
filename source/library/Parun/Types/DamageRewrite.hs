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
-- event. Only the Prevent arms are prevention effects (CR 615.1a), and only
-- they fire CR 615.13's triggers (Parun.Engine.Replacement.prevents).
--
-- PreventAll cancels the event outright (CR 615.6); with Uses.Once beside it,
-- it is CR 615.8's "the next time".
--
-- PreventNext is CR 615.7's shield, its Natural the REMAINING amount of damage,
-- rewritten in place on the row that carries it and dropped at 0. Engine-baked,
-- never authored.
--
-- Scale is an amount, a Quantity in it read against the row's source as the
-- event would happen.
--
-- Redirect is CR 614.9's redirection effect: the RECIPIENT is replaced and
-- nothing else is. A RedirectDestination.Fixed destination is engine-baked and
-- never authored (Parun.EffectLintSpec's engineOnlyOffends); a
-- RedirectDestination.ControllerOf is settled at the damage event, so a card
-- may print it.
data DamageRewrite effect
  = PreventAll
  | -- | CR 122.1c: prevent the damage and remove a shield counter; a prevention (CR 615.1a).
    --
    -- One counter prevents every simultaneous event, whatever the amount
    -- (docs/decisions/whether-one-shield-counter-covers-two-simultaneous-hits.md).
    PreventRemovingShieldCounter
  | -- | CR 615.1a: the row's permanent pays a counter per 1 damage, even unpreventable (CR 615.12).
    --
    -- It counts damage, which has to be divided
    -- (Parun.Engine.Replacement.allocations;
    -- docs/decisions/whether-a-permanents-counters-are-divided-among-simultaneous-damage.md).
    PreventRemovingCounters (CounterKind.CounterKind Keyword.Keyword)
  | PreventNext Natural.Natural
  | -- | CR 615.10 / 615.8: leaves this much of each applicable damage event, preventing the rest.
    --
    -- A redirect landing a second event of one source on one recipient shares
    -- the floor (Parun.Engine.Replacement.floorLeft). Not Scale (Exactly n),
    -- which is no prevention (CR 615.1a) and would raise a SMALLER event to the
    -- number.
    PreventAllBut Natural.Natural
  | -- | CR 702.64a: stops this much of each applicable damage event and lets the rest through.
    --
    -- Not PreventNext: rule 702.64b renews the ceiling per source and time, so
    -- nothing is written back. A redirect landing a second event of one source
    -- on one recipient shares it (Parun.Engine.Replacement.ceilingLeft).
    --
    -- The CeilingSpan can widen "per source and recipient" to the source's every
    -- recipient or the recipient's every source, divided over the damage as
    -- proposed
    -- (data/scenarios/cover-of-winter-prevents-x-of-a-tramplers-damage-in-all-divided-by-you.json,
    -- docs/decisions/whether-a-ceiling-divided-across-recipients-meets-damage-a-replacement-adds.md).
    --
    -- With a number between, the ceiling is drawn at random each time, from that
    -- least to the Quantity (Parun.Engine.Replacement.drawCeilings).
    PreventUpTo CeilingSpan.CeilingSpan (Maybe Natural.Natural) Quantity.Quantity
  | -- | CR 615.1a / 107.1a: prevent half of each applicable damage event, rounded as printed.
    --
    -- (data/scenarios/gisela-blade-of-goldnight-halves-the-whole-when-pariah-lands-after-her-wurm-settled.json)
    PreventHalf Rounding.Rounding
  | Scale Scaling.Scaling
  | -- | CR 614.1a / 706.1: adds the result of a die of this many sides, rolled by the row's controller.
    --
    -- Rolled once for each damage event the row applies to, as it applies
    -- (docs/decisions/how-many-dice-goblin-bowling-team-rolls-for-simultaneous-damage.md).
    AddDieRoll Natural.Natural
  | Redirect (RedirectDestination.RedirectDestination Recipient.Recipient)
  | -- | CR 614.9's redirection with a REMAINING amount, spent in place and the row dropped at 0.
    --
    -- A redirect, not a prevention (CR 615.1a), so its countdown rests on
    -- Harm's Way's rulings and not on CR 615.7. Engine-baked, never authored.
    RedirectNext Natural.Natural (RedirectDestination.RedirectDestination Recipient.Recipient)
  | -- | CR 614.9's redirection to the one permanent on the battlefield this Filter describes.
    --
    -- A filter admitting none or several redirects nowhere
    -- (Parun.Engine.Replacement.printedDestination).
    --
    -- Unprinted: a static redirection to a PLAYER, whom a Filter cannot
    -- describe, other than Redirect's ControllerOf (Harsh Judgment, Treacherous
    -- Link). Those printed are one-shot resolutions, baked into Redirect by
    -- Effect.RedirectDamage (Scryfall `o:/dealt to you instead/`, 2026-08-28).
    RedirectMatching (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1a: the damage does not happen and these effects run instead, in printed order.
    --
    -- The second sequence is the "If you can't" after them, run INSTEAD of the
    -- first where it cannot be carried out in full (CR 118.3, 118.12;
    -- docs/decisions/whether-a-replacements-if-you-cant-instruction-is-carried-out-in-part.md).
    RunEffects (Seq.Seq effect) (Seq.Seq effect)
  | -- | CR 614.1a: the row's face-down permanent is turned up first, then the damage happens.
    --
    -- Minted from Parun.Types.FaceDownState's `turnsUpBefore`, never printed.
    TurnFaceUp
  | -- | CR 614.1a: the row's source also deals that much to the damage source's controller.
    --
    -- Engine-baked, never authored.
    AlsoToSourceController
  | -- | CR 614.1a / 701.69a: the row's permanent has its damage healed before the event happens.
    HealSourceFirst
  deriving (Eq, Ord, Show)
