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
-- event. PreventAll cancels it outright -- CR 615.6, a prevented event never
-- happens. Its producers differ only in what the pattern and the use count
-- beside this rewrite say: Fog authors one on the card and shields nobody in
-- particular, Effect.PreventAllDamage bakes one over a named recipient
-- (Selfless Squire), and Effect.NextDamageInstance bakes the same rewrite
-- with Uses.Once beside it, which is the whole of CR 615.8's "the next time"
-- (Deflecting Palm).
--
-- CR 615.1a is what makes the Prevent arms below a different KIND of rewrite from
-- the ones under them, rather than merely a different amount: an effect that uses
-- the word "prevent" is a prevention effect, so only those prevent anything, and
-- only they fire CR 615.13's triggers.
-- Parun.Engine.Replacement.prevents is that classification.
--
-- PreventNext is CR 615.7's shield (Mending Hands), and its Natural is the
-- REMAINING amount, rewritten in place on the row that carries it and dropped
-- once it reaches 0. It lives here rather than as a counted arm of
-- Parun.Types.Uses because CR 615.7 counts only the amount of damage, not the
-- number of events: a counted Uses would spend a shield partially covering a
-- 5-damage event as though it had covered the whole of it. Engine-baked, never
-- authored, since a shield names the permanent or player it shields, chosen at
-- resolution; Effect.PreventNextDamage is the one producer.
--
-- Scale is Furnace of Rath's "double that damage ... instead", reusing
-- Parun.Types.Scaling rather than a Double arm -- the difference between doubling
-- and tripling is a number, and CounterR and TokenR speak the same vocabulary.
-- Tok-Tok, Volcano Born's "that much damage plus 1 ... instead" is the same arm
-- with Scaling's AddMore, which is why the reuse was worth having, and CR
-- 614.1a's "instead" with an amount is Scaling's Exactly: a literal (Galvanic
-- Blast), or a Quantity read against the row's source as the event would happen
-- (Ojer Axonil, Deepest Might's "damage equal to Ojer Axonil's power").
--
-- Redirect is CR 614.9's redirection effect (Turn the Tables): the event's
-- RECIPIENT is replaced and nothing else is. A rule-614 replacement, not a rule
-- 615 prevention -- it never says "prevent" (CR 615.1a) -- so `prevents` refuses
-- it and CR 615.13's trigger never sees it. A RedirectDestination.Fixed
-- destination is engine-baked and never authored, exactly as
-- DamagePattern.whichRecipient is: card data cannot name an ObjectId, so
-- Resolve's RedirectDamage arm is the one producer, and Parun.EffectLintSpec's
-- engineOnlyOffends is what keeps the corpus off it. A
-- RedirectDestination.ControllerOf names no id and is settled at the damage
-- event (Aegis of Honor), so a card may print it (Harsh Judgment, Treacherous
-- Link).
--
-- RunEffects is CR 614.1a's "instead" with an ACTION rather than an amount or a
-- destination -- Kill-Suit Cultist's "destroy that creature instead". The damage
-- event does not happen and the effects run in its place. NOT a prevention: the
-- clause never says "prevent" (CR 615.1a), so `prevents` refuses it and CR
-- 615.13's trigger never sees it.
--
-- Parametric in the EFFECT for the reason Parun.Types.DamageR gives, and the arm
-- that forces the parameter onto this type; Parun.Types.EntryRewrite's RunEffects
-- is the same arm one rewrite type over.
--
-- RedirectMatching is the CARD-PRINTED half of that same question, and the two
-- are not one arm for DamagePattern's `whichRecipient` / `whatRecipient`
-- reason: Redirect names an id the engine baked, where this one DESCRIBES the
-- destination by characteristic -- Pariah's "is dealt to enchanted creature
-- instead" is `Filter.IsHostOfSource`, and Veteran Bodyguard's "is dealt to this
-- creature instead" is `Filter.IsSource`.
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
  | -- | CR 615.1a / Rock Hydra: the row's own permanent pays one counter of this
    -- kind for each 1 damage prevented, and pays it for damage that can't be
    -- prevented too (its ruling; CR 615.12).
    --
    -- Not PreventRemovingShieldCounter: that costs one counter however much is
    -- prevented, and this counts damage, which has to be divided
    -- (Parun.Engine.Replacement.allocations;
    -- docs/decisions/whether-a-permanents-counters-are-divided-among-simultaneous-damage.md).
    PreventRemovingCounters (CounterKind.CounterKind Keyword.Keyword)
  | PreventNext Natural.Natural
  | -- | CR 615.10 / 615.8: a prevention that leaves this much of each applicable damage
    -- event standing and prevents the rest -- Temple Altisaur's "prevent all but
    -- 1 of that damage", and Forcefield's one instance with Uses.Once beside it.
    --
    -- A FLOOR on what survives, and thereby the opposite of PreventNext's and
    -- PreventUpTo's ceiling on what is stopped: the rule's shield "will apply
    -- separately to
    -- damage from other applicable events", so nothing is written back. A redirect
    -- (Pariah) landing a second event of one source on one recipient is the
    -- same event, so it shares the floor (Parun.Engine.Replacement.floorLeft).
    --
    -- Not Scale (Exactly n) with the same number, which is what makes this its
    -- own arm: that one never says "prevent", so CR 615.1a would classify it
    -- out of `prevents` and out of CR 615.13's trigger. The two also disagree
    -- on an event SMALLER than the number -- Exactly would raise a 1 to a 3.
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
    -- QUEUED rather than run where the rewrite applies, for the reason
    -- Parun.Types.PendingReplacementEffect gives: the module that applies a
    -- replacement is below the one that can run a card's effects.
    --
    -- The second sequence is the "If you can't" after them, Nefarious Lich's
    -- loss of the game, run INSTEAD of the first where it cannot be carried
    -- out in full (CR 118.3, 118.12;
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
