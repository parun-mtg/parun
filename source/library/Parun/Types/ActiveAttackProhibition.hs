{-# LANGUAGE Safe #-}

module Parun.Types.ActiveAttackProhibition where

import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 508.1c / 611.1: a stored, resolution-generated ATTACKING RESTRICTION,
-- held in StoredEffects.attackProhibitions (Netter en-Dal's "target creature
-- can't attack this turn"). Outside the layer system (CR 613.11).
-- Runtime-only: card data writes the printed carrier,
-- Parun.Types.ForbidAttack.
--
-- A row naming no 'aimedAt' is read by
-- Parun.Engine.CombatRestriction.attackProhibited, an aimed one by its
-- cantAttackPlayer.
--
-- 'affected' holds ids where the printed carrier holds an ObjectRef: the ref is
-- read ONCE, as the ability resolves. Its Matching arm is CR 611.2c's carve-out
-- and stays a Filter, re-read at each declaration.
--
-- `controller` is STORED: a sorcery is in a graveyard by the time its
-- restriction is read, and 'aimedAt' asks CR 109.5's "you" of it.
--
-- `expiry` decides when a Parun.Engine.Expiry sweep drops it (CR 514.2, 611.2a,
-- 611.2b). A window that BEGINS later (Expiry.DuringTurnOf,
-- Expiry.DuringAddedCombatPhase) is held back by
-- Parun.Engine.CombatRestriction.liveAttackProhibitions, which every reader
-- must go through.
--
-- `timestamp` is stored for CR 613.7. No rule observes it, since two
-- prohibitions cannot conflict; Parun.Engine.PlayerView.ruleChanges reads it.
data ActiveAttackProhibition = MkActiveAttackProhibition
  { source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    affected :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId,
    -- | Nothing is a restriction on attacking at all.
    aimedAt :: Maybe AimedAt.AimedAt
  }
  deriving (Eq, Ord, Show)
