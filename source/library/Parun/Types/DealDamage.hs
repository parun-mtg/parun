{-# LANGUAGE Safe #-}

module Parun.Types.DealDamage where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.ExcessDestination as ExcessDestination
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 120.1: deal damage to the objects and players its clauses name.
data DealDamage = MkDealDamage
  { -- | THE SENTENCE'S CLAUSES (Parun.Types.DamagePart), dealt together as one batch (CR 608.2f).
    --
    -- Two clauses naming ONE recipient are one event of the total
    -- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md).
    --
    -- (data/scenarios/damage-replacement/cr-608-2f-creatures-and-players-in-one-sentence-are-one-batch.json,
    -- data/scenarios/damage-replacement/cr-120-4-one-sentence-naming-alice-twice-deals-her-one-event-of-6.json)
    parts :: Seq.Seq DamagePart.DamagePart,
    -- | CR 120.2b: the slot naming what deals it (CR 120.1); Nothing is CR 113.7's default source.
    --
    -- A slot naming SEVERAL objects names several dealers: every one deals to
    -- every recipient in the one batch (CR 608.2f), and an amount reading this
    -- slot reads the one dealer whose damage it is
    -- (data/scenarios/allies-at-last-a-shield-is-divided-between-its-two-dealers.json,
    -- data/scenarios/master-of-the-wild-hunt-a-shield-is-divided-between-the-wolves.json).
    --
    -- Unprinted: several dealers beside `excess` or `excessTally`.
    -- Parun.Codec.DealDamage refuses the pair.
    --
    -- An empty slot, or a TARGET become illegal (CR 608.2b), deals nothing, not
    -- damage from the resolving object instead. A slot an earlier move bound
    -- names the card in its new zone
    -- (data/scenarios/selfless-exorcist-is-destroyed-by-an-exiled-deathtouch-card-whose-owner-gains-the-life.json).
    dealer :: Maybe SlotName.SlotName,
    -- | The dealers when found as the instruction runs (CR 608.2h), each bound under `dealer`.
    --
    -- Every one deals in the one batch (CR 608.2f), dealers named by several
    -- target slots included
    -- (data/scenarios/graceful-takedown-a-shield-is-divided-between-its-two-slots-dealers.json).
    -- Parun.Codec.DealDamage refuses it without a `dealer`.
    dealers :: Maybe ObjectRef.ObjectRef,
    -- | CR 120.4a: WHERE THE EXCESS GOES; Nothing leaves the whole amount on the recipient.
    --
    -- Parun.Engine.Damage.redirectExcess must run before
    -- Parun.Engine.Damage.applyDamage: a prevention effect on the redirected
    -- player applies to the redirected half (CR 120.4b).
    excess :: Maybe ExcessDestination.ExcessDestination,
    -- | Where to record the total ACTUALLY dealt, after prevention and redirection (CR 120.4b).
    tally :: Maybe SlotName.SlotName,
    -- | Where to bind, as a group, the objects and players actually dealt damage (CR 120.4b).
    damaged :: Maybe SlotName.SlotName,
    -- | Where to record how much of `tally`'s damage was EXCESS (CR 120.10).
    --
    -- Beside `excess`, how much was sent there instead, before prevention
    -- (CR 120.4a).
    excessTally :: Maybe SlotName.SlotName,
    -- | CR 615.12: THIS instruction's damage can't be prevented; False says nothing.
    unpreventable :: Bool,
    -- | The Countering Runner's "psychic damage": no life is lost, and 20 loses the game.
    psychic :: Bool
  }
  deriving (Eq, Ord, Show)
