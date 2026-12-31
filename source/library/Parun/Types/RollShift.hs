{-# LANGUAGE Safe #-}

module Parun.Types.RollShift where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.RollAdjustment as RollAdjustment

-- | CR 706.2b's second step: how far a modifier moves a die's result, and which
-- ways its payer may choose from.
data RollShift = MkRollShift
  { amount :: Natural.Natural,
    ways :: NonEmpty.NonEmpty RollAdjustment.RollAdjustment,
    -- | CR 706.2a: whether it applies to every die it reaches, its first way, with nobody asked.
    mandatory :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "Increase or decrease", and the value the codec elides.
eitherWay :: NonEmpty.NonEmpty RollAdjustment.RollAdjustment
eitherWay = RollAdjustment.Increase NonEmpty.:| [RollAdjustment.Decrease]
