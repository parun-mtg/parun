{-# LANGUAGE Safe #-}

module Parun.Types.ColorSpread where

import qualified Numeric.Natural as Natural

-- | How CR 105.4's colour choice spreads over the units one AddMana instruction
-- adds (Parun.Types.ManaProduction.AnyColor, Parun.Types.ManaAmong.spread).
data ColorSpread
  = -- | One choice for every unit, "three mana of any one color" (CR 105.4).
    OneColor
  | -- | A choice per unit, "X mana in any combination of colors" (CR 105.4).
    AnyCombination
  | -- | A choice per run of this many units, no colour chosen twice (CR 105.4).
    DifferentColors Natural.Natural
  deriving (Eq, Ord, Show)
