{-# LANGUAGE Safe #-}

module Parun.Types.Equip where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure

-- | The payload of Parun.Types.Keyword's Equip arm: CR 702.6a's "Equip [cost]",
-- with CR 702.6c's "Equip [quality] creature" and CR 702.6e's "Equip
-- planeswalker" as fields on it.
--
-- `timesEachTurn` is CR 602.5b's rider printed after the keyword. `costChoices`
-- holds the choices printed inside the [cost] ("Pay {3} or discard a card"),
-- each list one CostChoice of the minted ability (CR 702.6a, 602.2b).
-- `definedX` is CR 107.3c's X, defined as that characteristic of the Equipment
-- itself.
data Equip keyword = MkEquip
  { cost :: Cost.Cost keyword,
    costChoices :: [NonEmpty.NonEmpty (Cost.Cost keyword)],
    definedX :: Maybe Measure.Measure,
    quality :: Maybe (Filter.Filter keyword),
    target :: EquipTarget.EquipTarget,
    timesEachTurn :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
