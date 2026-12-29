{-# LANGUAGE Safe #-}

module Parun.Types.ExileMaterials where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's ExileMaterials arm: CR
-- 702.167a's "Exile [materials] from among permanents you control and\/or cards
-- in your graveyard", exiling this many matching objects out of the two zones
-- taken together.
--
-- `count` is exact where orMore is False (Tithing Blade) and a minimum where it
-- is True, the payer saying how many above it to exile (Paleontologist's
-- Pick-Axe).
--
-- The one Filter is matched against each candidate's CR 613 projection in both
-- zones, CR 702.167b's exception to CR 109.2.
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
