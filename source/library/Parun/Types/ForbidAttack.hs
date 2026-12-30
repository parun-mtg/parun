{-# LANGUAGE Safe #-}

module Parun.Types.ForbidAttack where

import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | The payload of Parun.Types.Effect's ForbidAttack arm: CR 508.1c's
-- restriction over the creatures 'affected' describes, barring only the
-- announcements 'aimedAt' names where it is stated (CR 802.3a).
--
-- 'affected' is a class, never enumerated at resolution (CR 611.2c), and unlike
-- a Parun.Types.CombatRestriction this outlives its source (CR 611.2a).
data ForbidAttack = MkForbidAttack
  { duration :: Duration.Duration,
    affected :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef,
    -- | Nothing is a restriction on attacking at all.
    aimedAt :: Maybe AimedAt.AimedAt
  }
  deriving (Eq, Ord, Show)
