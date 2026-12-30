{-# LANGUAGE Safe #-}

module Parun.Types.ActivePlayerEffect where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 611.1 / 613.11: a stored, resolution-generated player or rules-modifying
-- continuous effect, held in StoredEffects.playerEffects. Stored because the
-- object that made it may be gone; the printed carrier
-- (Parun.Types.PlayerStaticAbility) is re-derived live.
--
-- `controller` is STORED, where ContinuousEffect stores none: Silence is an
-- INSTANT, so by the time its effect is live no permanent's projected
-- controller answers "your opponents".
--
-- `scope`'s Scoped arm stays DYNAMIC: CR 611.2c's freeze of the affected set
-- excepts rules-modifying effects. The Named arm is the seat the ability
-- TARGETED (CR 601.2c), baked by Resolve because the resolution's bindings are
-- gone afterwards.
--
-- `timestamp` (CR 613.7b) is READ: Parun.Engine.PlayerEffect.applying merges
-- these rows with the printed carrier's by it, so CR 613.10's and 613.11's
-- order holds across the two (Sea Gate Restoration against The Ten Rings, the
-- cr-613-11-* scenarios under data/scenarios/player-effect, is the proof).
--
-- Runtime-only: card data writes Parun.Types.PlayerStaticAbility, never one of
-- these.
data ActivePlayerEffect = MkActivePlayerEffect
  { -- | The object that resolved, or CR 113.7's source of an ability. Often an
    -- id nothing holds any more (CR 400.7), and still needed: CR 608.2h's
    -- last-known record is filed under it, which is how
    -- Parun.Engine.SourceContext.choicesOf answers its chosen colour and
    -- subtype. Filter.IsSource answers False for a dead id.
    source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    -- | CR 608.2h / 611.2a: what `source` had chosen as the effect began, baked
    -- so a later choice by the same permanent leaves this row's alone.
    choices :: SourceChoices.SourceChoices,
    timestamp :: Timestamp.Timestamp,
    -- | Bookkeeping.nextEventGroup as the effect began, which orders it among
    -- the turn's logged activations (Parun.Types.PastActivation.loggedAt), as
    -- `timestamp` cannot.
    began :: EventGroup.EventGroup,
    expiry :: Expiry.Expiry,
    scope :: AffectedPlayers.AffectedPlayers PlayerId.PlayerId,
    effect :: PlayerEffect.PlayerEffect,
    -- | CR 607.5: the name of the activated or triggered ability whose
    -- resolution began the effect (Parun.Engine.Resolve.Slots.resolvingAbilityName),
    -- so a reference to cards exiled with `source` reads that ability's pair.
    -- Nothing for an unnamed one or a spell.
    ability :: Maybe AbilityName.AbilityName,
    -- | The objects a Filter.IsBound in `effect` names: a slot the resolution
    -- bound, captured as the row begins (Vexing Shusher's "target spell"), or
    -- CR 611.2a's "that spell" beside a Duration.UntilUsed grant, bound later
    -- by Parun.Engine.Cast.bindUser (Savage Summoning).
    slots :: Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
