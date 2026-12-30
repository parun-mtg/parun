{-# LANGUAGE Safe #-}

module Parun.Types.RequireBlock where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | CR 509.1c's requirement that the blockers named block the attackers named, for this duration.
--
-- BOTH sides name creatures and are NOT interchangeable: values swapped between
-- them would still decode.
data RequireBlock = MkRequireBlock
  { duration :: Duration.Duration,
    -- | CR 611.2c: Named is read once at resolution, Matching re-read as blocks are declared.
    blocker :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef,
    -- | The attacker to be blocked; Nothing is any, and Matching a class CR 611.2c keeps live.
    attacker :: Maybe (RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef),
    -- | AnySubject is "must be blocked if able": one requirement each that any one blocker obeys.
    arity :: RequirementArity.RequirementArity
  }
  deriving (Eq, Ord, Show)
