{-# LANGUAGE Safe #-}

module Parun.Types.ActiveAttackRequirement where

import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 508.1d / 613.11: a stored, resolution-generated ATTACKING REQUIREMENT,
-- held in StoredEffects.attackRequirements. Parun.Types.AttackRequirement is
-- the PRINTED carrier.
--
-- The subject is a Named id the resolution froze (Alluring Siren TARGETS its
-- creature), or a Matching class CR 611.2c keeps dynamic (Taunt).
--
-- The object, where one is named, is ONE of CR 508.1b's announcements: by
-- Alluring Siren's ruling "attacks you" is not obeyed by attacking a
-- planeswalker you control. Goad (CR 701.15b) wants the COMPLEMENT of a seat,
-- which this field cannot say: it rides Object.goadedBy.
--
-- `expiry` decides when a Parun.Engine.Expiry sweep drops it (CR 514.2, 611.2a,
-- 611.2b). `timestamp` is CR 613.11's order. No rule observes it, since two
-- requirements cannot conflict; Parun.Engine.PlayerView.ruleChanges reads it.
--
-- Runtime-only: card data writes the printed carrier, never one of these.
data ActiveAttackRequirement = MkActiveAttackRequirement
  { source :: ObjectId.ObjectId,
    -- | CR 109.5's "you" for a Matching class, baked at resolution: the source
    -- is a sorcery in a graveyard by the time the class is read.
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    -- | The creatures that must attack -- CR 508.1d's subject axis.
    attacker :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId,
    -- | What it must attack -- CR 508.1d's object axis, as CR 508.1b's
    -- announcement. Nothing names none, so any announcement obeys it.
    defender :: Maybe AttackTarget.AttackTarget
  }
  deriving (Eq, Ord, Show)
