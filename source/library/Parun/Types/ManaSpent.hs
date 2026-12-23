{-# LANGUAGE Safe #-}

module Parun.Types.ManaSpent where

import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag

-- | The payload of Parun.Types.Quantity's ManaSpent arm: which of the mana spent
-- to pay for the object it counts (Parun.Types.Object.manaSpent).
data ManaSpent
  = -- | CR 601.2h: all of it -- rule 702.191a's "the amount of mana spent to
    -- cast that spell".
    Total
  | -- | CR 601.2h / 400.7d: the mana of that type spent on that portion of the
    -- cost -- Catharsis's "if {W}{W} was spent to cast it", Soul Burn's "the
    -- amount of {B} spent on X" -- stated as the wording says.
    OfType ManaType.ManaType CostPortion.CostPortion ColorWording.ColorWording
  | -- | CR 601.2h / 106.1a: how many of the five colors the mana spent includes --
    -- Converge's "the number of colors of mana spent to cast this spell".
    Colors
  | -- | CR 106.3 / 601.2h / 400.7d: how many units carrying that production
    -- tag were spent -- Bat Colony's "for each mana from a Cave spent to cast it".
    Tagged ProductionTag.ProductionTag
  deriving (Eq, Ord, Show)
