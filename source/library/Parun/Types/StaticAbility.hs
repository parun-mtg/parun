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

-- | A card's printed static continuous ability (CR 604.1 / 604.2), gathered live
-- from every battlefield permanent by the projection, with the permanent's own
-- timestamp (CR 613.7a).
--
-- One affected set, MANY modifications: an effect applying in several layers
-- keeps applying to the same set of objects in each (CR 613.6). Humility is ONE
-- ability whose parts land in layers 6 and 7b; as two abilities its filter
-- would be asked once per layer and could give two answers.
--
-- NonEmpty, so that a malformed `"modifications": []` fails to decode. Its
-- order is the card's PRINTED order; Projection.layer decides the application
-- order (CR 613.1).
--
-- Parametric in the `ability` a modification can grant, so that a static
-- ability can itself be granted without a module cycle:
-- Parun.Types.GrantedAbility ties the knot.
data StaticAbility ability = MkStaticAbility
  { affected :: Affected.Affected,
    -- | CR 604.1: the ability's "as long as" clause (Kird Ape's "as long as you
    -- control a Forest"), or Nothing for one that functions unconditionally.
    --
    -- NOT a duration: a "for as long as" duration (CR 611.2b,
    -- Parun.Types.Duration.ForAsLongAs) ENDS a stored effect for good, while
    -- this gate is re-asked on every projection (CR 611.3a, 613.5) and so turns
    -- the effect off and on again.
    condition :: Maybe Condition.Condition,
    -- | CR 113.6b: the zones this ability STATES it functions in -- Anger's "as
    -- long as this card is in your graveyard" -- and empty for an ability that
    -- states none, which leaves CR 113.6's own defaults standing.
    --
    -- Structural rather than a Condition: CR 113.6 decides which zone's walk
    -- gathers an ability at all, BEFORE the "as long as" clause (CR 611.3a) is
    -- asked, so a condition could narrow a gather but never widen one.
    --
    -- A stated set OVERRIDES the defaults, CR 113.6f's included: Viral
    -- Spawning's Corrupted ability grants flashback and names the graveyard, so
    -- it does not also function on the stack.
    --
    -- CR 113.6c's zones an ability does NOT function in need no second field:
    -- Grist, the Hunger Tide's "as long as Grist isn't on the battlefield" is
    -- every zone but the battlefield.
    functionsFrom :: Set.Set Zone.Zone,
    -- | Titania's Song's "If this enchantment leaves the battlefield, this effect
    -- continues until end of turn"; Nothing where the effect ends with the
    -- permanent (CR 604.2).
    --
    -- Parun.Engine.Event.Leave.lingeringHandover stores the effect as the
    -- permanent leaves, as if a resolution had made it, so the live `affected`
    -- set is fixed right then (CR 611.2c):
    -- docs/decisions/whether-a-lingering-static-effects-set-is-fixed-as-its-permanent-leaves.md.
    lingers :: Maybe Duration.Duration,
    -- | The name another clause of the same card uses to refer to this ability,
    -- or Nothing; the same reference Parun.Types.ActivatedAbility.name is, read
    -- by CR 613.1f's Modification.LoseNamedAbility.
    name :: Maybe AbilityName.AbilityName,
    -- | CR 604.3a: a characteristic-defining ability, which CR 613.3 applies
    -- before every other effect in its layer. Honoured only while printed (or
    -- copied or text-acquired): a granted one is ordinary (CR 604.3a(2)).
    -- Parun.CardSpec's CR 604.3a lint holds every flagged ability to the
    -- rule's shape.
    characteristicDefining :: Bool,
    modifications :: NonEmpty.NonEmpty (Modification.Modification ability)
  }
  deriving (Eq, Ord, Show)
