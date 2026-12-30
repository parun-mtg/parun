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
-- continuous effect. Runtime-only: card data writes
-- Parun.Types.PlayerStaticAbility.
--
-- `controller` is STORED: an instant's effect is live when no permanent's
-- projected controller answers "your opponents".
--
-- `scope`'s Scoped arm stays DYNAMIC, CR 611.2c's freeze excepting
-- rules-modifying effects. The Named arm is the seat the ability TARGETED
-- (CR 601.2c), baked because the resolution's bindings are gone afterwards.
--
-- `timestamp` (CR 613.7b) is READ: Parun.Engine.PlayerEffect.applying merges
-- these rows with the printed carrier's by it, so CR 613.10's and CR 613.11's
-- order holds across the two (data/scenarios/player-effect's Ten Rings
-- scenarios).
data ActivePlayerEffect = MkActivePlayerEffect
  { -- | The object that resolved, or CR 113.7's source of an ability.
    --
    -- Often an id nothing holds any more (CR 400.7), still needed because
    -- CR 608.2h's last-known record is filed under it. Filter.IsSource answers
    -- False for a dead id.
    source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    -- | CR 608.2h / 611.2a: what `source` had chosen as the effect began.
    choices :: SourceChoices.SourceChoices,
    timestamp :: Timestamp.Timestamp,
    -- | Bookkeeping.nextEventGroup as the effect began, ordering it among the turn's activations.
    began :: EventGroup.EventGroup,
    expiry :: Expiry.Expiry,
    scope :: AffectedPlayers.AffectedPlayers PlayerId.PlayerId,
    effect :: PlayerEffect.PlayerEffect,
    -- | CR 607.5: the name of the ability whose resolution began it; Nothing if unnamed or a spell.
    ability :: Maybe AbilityName.AbilityName,
    -- | The objects a Filter.IsBound in `effect` names, captured as the row begins.
    --
    -- Beside a Duration.UntilUsed grant, CR 611.2a's "that spell" is bound
    -- later, by Parun.Engine.Cast.bindUser.
    slots :: Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
