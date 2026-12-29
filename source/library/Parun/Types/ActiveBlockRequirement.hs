{-# LANGUAGE Safe #-}

module Parun.Types.ActiveBlockRequirement where

import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 509.1c / 613.11: a stored, resolution-generated BLOCKING REQUIREMENT,
-- held in StoredEffects.blockRequirements. Stored because the object that made
-- it may be gone; the printed carrier (Parun.Types.BlockRequirement) is
-- re-derived live.
--
-- The subject and attacker axes are Parun.Types.ActiveAttackRequirement's: a
-- Named id the resolution froze (provoke, CR 702.39a), or a Matching class CR
-- 611.2c keeps dynamic (Alluring Scent).
--
-- `timestamp` orders (CR 613.7, 613.11) and also names the RESOLUTION a row
-- came from: the rows one AnySubject requirement stored are one group
-- (Parun.Engine.BlockRequirement's storedGroups).
--
-- Runtime-only: card data writes the printed carrier, never one of these.
data ActiveBlockRequirement = MkActiveBlockRequirement
  { source :: ObjectId.ObjectId,
    -- | CR 109.5's "you" for a Matching class, baked at resolution:
    -- Parun.Types.ActiveAttackRequirement's reason.
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    -- | The creatures that must block -- CR 509.1c's subject axis.
    blocker :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId,
    -- | The attacking creatures to be blocked; Nothing names none.
    attacker :: Maybe (RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId),
    -- | Parun.Types.RequireBlock's `arity`.
    arity :: RequirementArity.RequirementArity
  }
  deriving (Eq, Ord, Show)
