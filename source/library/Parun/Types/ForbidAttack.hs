{-# LANGUAGE Safe #-}

module Parun.Types.ForbidAttack where

import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | The payload of Parun.Types.Effect's ForbidAttack arm: CR 508.1c's
-- restriction over the creatures 'affected' describes for this duration, and,
-- when 'aimedAt' is stated, barring only the announcements it names (CR
-- 802.3a).
--
-- Parun.Types.RestrictedCreatures and not an ObjectRef: CR 611.2c makes
-- "creatures can't attack you" a class, which cannot be enumerated once at
-- resolution. Not a Parun.Types.CombatRestriction, which is gathered live off a
-- SOURCE on the battlefield: this outlives its source (CR 611.2a).
data ForbidAttack = MkForbidAttack
  { duration :: Duration.Duration,
    affected :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef,
    -- | Nothing is a restriction on attacking at all. Elided rather than written
    -- null.
    aimedAt :: Maybe AimedAt.AimedAt
  }
  deriving (Eq, Ord, Show)
