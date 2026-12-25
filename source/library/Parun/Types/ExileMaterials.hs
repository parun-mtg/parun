{-# LANGUAGE Safe #-}

module Parun.Types.ExileMaterials where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's ExileMaterials arm: CR 702.167a's
-- "Exile [materials] from among permanents you control and\/or cards in your
-- graveyard", exiling this many matching objects out of the two zones taken
-- together.
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.MoveCardsFromGraveyard is.
--
-- count is Parun.Types.MoveCardsFromGraveyard's reading where orMore is False:
-- the objects are chosen and counted exactly, which is Tithing Blade's "Craft
-- with creature". Where orMore is True it is a MINIMUM and the payer says how
-- many above it to exile, which is rule 702.167a's "[materials] is a description
-- of one or more objects" taken at its word -- Paleontologist's Pick-Axe's
-- "Craft with one or more creatures" and Ore-Rich Stalactite's "Craft with four
-- or more red instant and\/or sorcery cards". Parun.Types.TapForTotalPower's
-- threshold posture, except that this one counts objects rather than summing a
-- characteristic, so the exact reading stays reachable beside it.
--
-- The Filter is matched against each candidate's CR 613
-- projection on both sides at once, which is CR 702.167b's exception to rule
-- 109.2 -- "creature" admits a creature on the battlefield and a creature card
-- in a graveyard, and the ONE criterion read over the two pools is what says so.
data ExileMaterials keyword = MkExileMaterials
  { count :: Natural.Natural,
    orMore :: Bool,
    whichObjects :: Filter.Filter keyword,
    -- | CR 702.167a: criteria the chosen materials meet one to one, each by a
    -- different object; empty is none. Throne of the Grim Captain's "a
    -- Dinosaur, a Merfolk, a Pirate, and a Vampire", where a changeling answers
    -- for one. Proved by its scenarios.
    oneEach :: [Filter.Filter keyword],
    -- | What the chosen materials must hold in common, if anything -- Eye of
    -- Ojer Taq's "two that share a card type" (CR 205.2a).
    -- Parun.Types.TapPermanents' field, for its reason.
    --
    -- Unprinted: beside oneEach. Parun.Codec.ExileMaterials refuses it.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
