{-# LANGUAGE Safe #-}

module Parun.Types.StaticAbility where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Zone as Zone

-- | CR 604.1 / 604.2: a card's printed static continuous ability, gathered live
-- by the projection, with the permanent's own timestamp (CR 613.7a).
--
-- One affected set and many modifications, since an effect applying in several
-- layers keeps its set in each (CR 613.6). Written as two abilities, Humility's
-- filter would be asked twice and could give two answers.
--
-- `modifications` is in printed order; Projection.layer decides the application
-- order (CR 613.1).
data StaticAbility ability = MkStaticAbility
  { affected :: Affected.Affected,
    -- | CR 604.1: the "as long as" clause, re-asked on every projection (CR 611.3a), if any.
    condition :: Maybe Condition.Condition,
    -- | CR 113.6b: the zones it states it functions in, overriding CR 113.6's; empty states none.
    functionsFrom :: Set.Set Zone.Zone,
    -- | How long the effect outlasts the permanent; Nothing where it ends with it (CR 604.2).
    --
    -- Its set is fixed as the permanent leaves (CR 611.2c):
    -- docs/decisions/whether-a-lingering-static-effects-set-is-fixed-as-its-permanent-leaves.md.
    lingers :: Maybe Duration.Duration,
    -- | The name another clause of the same card uses to refer to it, if any (CR 613.1f).
    name :: Maybe AbilityName.AbilityName,
    -- | CR 604.3a: characteristic-defining, applied first in its layer (CR 613.3) unless granted.
    characteristicDefining :: Bool,
    modifications :: NonEmpty.NonEmpty (Modification.Modification ability)
  }
  deriving (Eq, Ord, Show)
