{-# LANGUAGE Safe #-}

module Parun.Types.ActiveAttackRequirement where

import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 508.1d / 613.11: a stored, resolution-generated ATTACKING REQUIREMENT.
-- Runtime-only: card data writes Parun.Types.AttackRequirement.
--
-- The subject is a Named id the resolution froze, or a Matching class CR 611.2c
-- keeps dynamic.
--
-- The object is ONE of CR 508.1b's announcements: "attacks you" is not obeyed
-- by attacking a planeswalker you control. Goad (CR 701.15b) rides
-- Object.goadedBy instead.
--
-- No rule observes `timestamp`, since two requirements cannot conflict;
-- Parun.Engine.PlayerView.ruleChanges reads it.
data ActiveAttackRequirement = MkActiveAttackRequirement
  { source :: ObjectId.ObjectId,
    -- | CR 109.5's "you" for a Matching class, baked at resolution: the source may be gone.
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    -- | The creatures that must attack -- CR 508.1d's subject axis.
    attacker :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId,
    -- | What it must attack, as CR 508.1b's announcement; Nothing names none, so any obeys it.
    defender :: Maybe AttackTarget.AttackTarget
  }
  deriving (Eq, Ord, Show)
