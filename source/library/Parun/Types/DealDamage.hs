{-# LANGUAGE Safe #-}

module Parun.Types.DealDamage where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.ExcessDestination as ExcessDestination
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 120.1: deal damage to the objects and players its clauses name.
data DealDamage = MkDealDamage
  { -- | THE SENTENCE'S CLAUSES (Parun.Types.DamagePart), dealt TOGETHER: CR
    -- 608.2f makes one instruction over several recipient descriptions a single
    -- action. Molten Disaster's "each creature without flying and each player" is
    -- two clauses sharing an amount -- no single ObjectRef arm spans both sides
    -- -- and Char's "4 damage to any target and 2 damage to you" is two clauses
    -- whose amounts differ; Parun.ReplacementSpec's Molten Disaster and Char cases
    -- prove each is one batch, which is what a CR 615.7 shield covering a player
    -- and their permanents can tell apart.
    --
    -- Two clauses naming ONE recipient are one event of the total, not two
    -- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md),
    -- and Parun.Engine.Replacement.oneEventPerRecipient is where the sum
    -- happens. Char aimed at its own caster is the sentence, and
    -- Parun.ReplacementSpec's Ajani Steadfast emblem case is the proof.
    parts :: Seq.Seq DamagePart.DamagePart,
    -- | CR 120.2b: WHICH OBJECT DEALS IT, the source of the damage (CR 120.1).
    -- Nothing is the resolving object's source, CR 113.7's default; Just names
    -- a slot -- Rabid Bite's "target creature you control deals damage equal to
    -- its power". Everything asked of a source is asked of the dealer: its
    -- lifelink, deathtouch, infect, wither and toxic (CR 120.3).
    --
    -- A SlotName rather than an ObjectRef: it is the name an amount reads each
    -- dealer under. A dealer found as the effect runs is `dealers`' business.
    --
    -- A slot naming SEVERAL objects names several dealers, targeted or bound by
    -- an earlier instruction: every one deals to every recipient in the one
    -- batch (CR 608.2f), each the source of its own event, and an amount
    -- reading this slot reads the one dealer whose damage it is.
    -- data/scenarios/allies-at-last-a-shield-is-divided-between-its-two-dealers.json
    -- and
    -- data/scenarios/master-of-the-wild-hunt-a-shield-is-divided-between-the-wolves.json
    -- prove it.
    --
    -- Unprinted: several dealers beside `excess` or `excessTally`.
    -- Parun.Codec.DealDamage refuses the pair.
    --
    -- An empty slot, or a TARGET become illegal (CR 608.2b), deals nothing --
    -- not damage from the resolving object instead. A slot an earlier move
    -- bound names the card in its new zone, which
    -- data/scenarios/selfless-exorcist-is-destroyed-by-an-exiled-deathtouch-card-whose-owner-gains-the-life.json
    -- proves.
    dealer :: Maybe SlotName.SlotName,
    -- | The dealers when they are found as the instruction runs rather than
    -- named before it (CR 608.2h), each bound under `dealer` while its own
    -- amount is read: Judgment of Alexander's "each commander creature you
    -- control deals damage equal to its power". Nothing reads `dealer`'s slot
    -- instead. Every one deals in the one batch (CR 608.2f), the slot's case
    -- above:
    -- data/scenarios/judgment-of-alexander-a-shield-is-divided-between-the-commanders.json
    -- proves it. Dealers named by several target slots join here the same way,
    -- Graceful Takedown's enchanted creatures and other creature as one
    -- ObjectRef.AllOf:
    -- data/scenarios/graceful-takedown-a-shield-is-divided-between-its-two-slots-dealers.json
    -- proves the one batch. Parun.Codec.DealDamage refuses it without a
    -- `dealer`.
    dealers :: Maybe ObjectRef.ObjectRef,
    -- | CR 120.4a: WHERE THE EXCESS GOES -- Flame Spill's "Excess damage is
    -- dealt to that creature's controller instead". Nothing leaves the whole
    -- amount on the recipient.
    --
    -- Here rather than on Parun.Types.DamageEvent because the rewrite is keyed
    -- to the EFFECT, and combat damage can never state it (CR 510.1).
    -- Parun.Engine.Damage.redirectExcess runs before
    -- Parun.Engine.Damage.applyDamage, which is observable: a prevention effect
    -- on the redirected player applies to the redirected half (CR 120.4b).
    excess :: Maybe ExcessDestination.ExcessDestination,
    -- | Where to record how much damage the instruction ACTUALLY dealt, summed
    -- over every recipient, for a later effect of the same resolution to read as
    -- Quantity.InSlot -- Syphon Soul's "the damage dealt this way". Nothing for
    -- a sentence that never says it. The SETTLED total (CR 120.4b), after
    -- prevention and redirection: Parun.Types.LifeLoss's `tally`, for damage.
    tally :: Maybe SlotName.SlotName,
    -- | Where to bind, as a group, the objects and players the instruction
    -- actually dealt damage to (CR 120.4b), for a later effect to name --
    -- Incinerate's "a creature dealt damage this way", Chandra, Roaring Flame's
    -- "each player dealt damage this way". Settled like `tally`: a recipient
    -- whose damage was all prevented (CR 615) was dealt none and is not bound.
    damaged :: Maybe SlotName.SlotName,
    -- | Where to record how much of `tally`'s settled damage was EXCESS (CR
    -- 120.10), summed over the instruction's own recipients: Goblin Negotiation's
    -- "excess damage dealt to that creature this way". Beside `excess`, how much
    -- was sent there instead, before prevention (CR 120.4a): Megatron,
    -- Destructive Force's "if excess damage would be dealt to that creature".
    excessTally :: Maybe SlotName.SlotName,
    -- | CR 615.12: "the damage can't be prevented", said of THIS instruction's
    -- damage (Volcano Hellion), so each event it deals carries
    -- Parun.Types.DamageEvent.unpreventable. A sentence that says it of all
    -- damage for a duration is Parun.Types.PlayerEffect's DamageCantBePrevented
    -- instead (Skullcrack). False says nothing.
    unpreventable :: Bool
  }
  deriving (Eq, Ord, Show)
