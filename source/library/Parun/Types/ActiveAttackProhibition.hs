{-# LANGUAGE Safe #-}

module Parun.Types.ActiveAttackProhibition where

import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 508.1c / 611.1: a stored, resolution-generated ATTACKING RESTRICTION,
-- outside the layer system (CR 613.11). Runtime-only: card data writes
-- Parun.Types.ForbidAttack.
--
-- 'affected' holds ids because the printed ref is read ONCE, as the ability
-- resolves. Its Matching arm is CR 611.2c's carve-out, re-read at each
-- declaration.
--
-- `controller` is STORED: a sorcery is in a graveyard by the time 'aimedAt'
-- asks CR 109.5's "you" of its restriction.
--
-- Every reader must go through
-- Parun.Engine.CombatRestriction.liveAttackProhibitions, which holds back a
-- window that BEGINS later (Expiry.DuringTurnOf,
-- Expiry.DuringAddedCombatPhase).
--
-- No rule observes `timestamp`, since two prohibitions cannot conflict;
-- Parun.Engine.PlayerView.ruleChanges reads it.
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
