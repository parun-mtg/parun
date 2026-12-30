{-# LANGUAGE Safe #-}

module Parun.Types.ExileMaterials where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's ExileMaterials arm:
-- CR 702.167a's exile of this many matching objects out of the permanents you
-- control and your graveyard taken together.
--
-- `count` is exact where orMore is False and a minimum where it is True.
--
-- The one Filter is matched against each candidate's CR 613 projection in both
-- zones, CR 702.167b's exception to CR 109.2.
data ExileMaterials keyword = MkExileMaterials
  { count :: Natural.Natural,
    orMore :: Bool,
    whichObjects :: Filter.Filter keyword,
    -- | CR 702.167a: criteria the chosen materials meet one to one, each by a different object.
    --
    -- (data/scenarios/throne-of-the-grim-captain-s-craft-is-not-offered-when-a-changeling-would-answer-for-two.json)
    oneEach :: [Filter.Filter keyword],
    -- | What the chosen materials must hold in common, if anything, such as a type (CR 205.2a).
    --
    -- Unprinted: beside oneEach. Parun.Codec.ExileMaterials refuses it.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
