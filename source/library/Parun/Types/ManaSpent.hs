{-# LANGUAGE Safe #-}

module Parun.Types.ManaSpent where

import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag

-- | Which of the mana spent to pay for an object is counted (Parun.Types.Object.manaSpent).
data ManaSpent
  = -- | CR 601.2h: all of it.
    Total
  | -- | CR 601.2h / 400.7d: the mana of that type spent on that portion, stated as worded.
    OfType ManaType.ManaType CostPortion.CostPortion ColorWording.ColorWording
  | -- | CR 601.2h / 106.1a: how many of the five colors the mana spent includes.
    Colors
  | -- | CR 106.3 / 601.2h / 400.7d: how many units carrying that production tag were spent.
    Tagged ProductionTag.ProductionTag
  deriving (Eq, Ord, Show)
