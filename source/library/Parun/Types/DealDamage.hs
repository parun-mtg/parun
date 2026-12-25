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
    -- | WHICH OBJECT DEALS IT -- CR 120.1's "an object that deals damage is the
    -- source of that damage", which CR 120.2b lets a spell or ability name for
    -- itself: "the spell or ability will specify which object deals that
    -- damage."
    --
    -- Nothing is CR 113.7's default and what every other damage-dealing card in
    -- the pool wants: Lightning Bolt's damage comes from Lightning Bolt, and the
    -- resolving object's source is the source. Just names a slot instead --
    -- Rabid Bite's "target creature you control deals damage equal to its power
    -- to target creature you don't control", where the DEALER is a targeted
    -- permanent and the sorcery is only the instruction.
    --
    -- The difference is observable and not bookkeeping: every rule that asks
    -- about a damage source asks about the dealer. CR 120.3f pays the dealer's
    -- lifelink to the DEALER's controller, CR 702.2b destroys on the dealer's
    -- deathtouch, and CR 120.3b/120.3d/120.3g read the dealer's infect, wither
    -- and toxic. Parun.Engine.Event.Damage.damageEvent reads all of them off the one
    -- ObjectId Parun.Engine.Resolve hands it, so naming a different object here
    -- redirects every one of them at once.
    --
    -- A SlotName rather than an ObjectRef, where a clause's ref above is the
    -- wider type: it is the name an amount reads each dealer under, and a
    -- dealer found as the effect runs is `dealers`' business.
    --
    -- A slot naming SEVERAL objects names several dealers, Allies at Last's "up
    -- to two target creatures you control each deal damage equal to their
    -- power": every one deals to every recipient in the one batch (CR 608.2f),
    -- each the source of its own event (CR 120.1), and an amount reading this
    -- slot reads the one dealer whose damage it is.
    -- data/scenarios/allies-at-last-a-shield-is-divided-between-its-two-dealers.json
    -- proves the batch by CR 615.7's choice. A group an earlier instruction
    -- bound deals the same way, Master of the Wild Hunt's "each Wolf tapped
    -- this way":
    -- data/scenarios/master-of-the-wild-hunt-a-shield-is-divided-between-the-wolves.json
    -- proves it.
    --
    -- Unprinted: several dealers beside `excess` or `excessTally`.
    -- Parun.Codec.DealDamage refuses the pair.
    --
    -- An empty slot deals nothing. A dealer that is a TARGET and has become
    -- illegal (CR 608.2b) leaves the instruction without that source and it
    -- does as much as it can -- not damage from the resolving object instead.
    -- A slot an earlier move bound names the card in its new zone, Selfless
    -- Exorcist's exiled card:
    -- data/scenarios/selfless-exorcist-is-destroyed-by-an-exiled-deathtouch-card-whose-owner-gains-the-life.json
    -- proves its characteristics are read there.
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
    -- | WHERE THE EXCESS GOES -- CR 120.4a's first sentence, which happens only
    -- when "an effect that's causing damage to be dealt STATES that excess
    -- damage that would be dealt to a permanent is dealt to another permanent or
    -- player instead". The effect states it, so the instruction carries it:
    -- Flame Spill's "Excess damage is dealt to that creature's controller
    -- instead".
    --
    -- Nothing is what a card that says nothing about excess carries: the damage
    -- event is not rewritten at all and the whole amount lands on the recipient,
    -- however much of it CR 120.6 makes redundant. Lightning Bolt at a 2/1 marks
    -- three.
    --
    -- Here rather than on Parun.Types.DamageEvent, where the amount and the
    -- recipient live, because CR 120.4a's rewrite is keyed to the EFFECT and
    -- combat damage can never state it (CR 510.1's assignment is not an effect).
    -- Parun.Engine.Damage.redirectExcess does the rewriting, on the events
    -- Parun.Engine.Resolve's DealDamage arm has built and before
    -- Parun.Engine.Damage.applyDamage sees them -- CR 120.4a strictly before CR
    -- 120.4b, which is observable: a prevention effect on the redirected player
    -- applies to the redirected half.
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
