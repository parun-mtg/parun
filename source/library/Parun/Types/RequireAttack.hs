{-# LANGUAGE Safe #-}

module Parun.Types.RequireAttack where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | The payload of Parun.Types.Effect's RequireAttack arm: CR 508.1d's
-- requirement that the creatures named attack, for this duration.
data RequireAttack = MkRequireAttack
  { duration :: Duration.Duration,
    -- | CR 611.2c: Named is read once at resolution, Matching re-read as attacks are declared.
    attacker :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef,
    -- | CR 508.1b: what they must attack; Nothing is obeyed by any announcement that rule admits.
    defender :: Maybe RecipientRef.RecipientRef
  }
  deriving (Eq, Ord, Show)
