{-# LANGUAGE Safe #-}

module Parun.Types.Scaling where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Quantity as Quantity

-- | CR 614.1: how a counting replacement rewrites the count.
data Scaling
  = Multiply Natural.Natural
  | -- | CR 107.1b: add this much, read as it applies (a slot, as installed), floored at zero.
    AddMore Quantity.Quantity
  | -- | CR 122.1: take away this many, SATURATING at zero, which removes the placement.
    --
    -- (data/scenarios/leaves-trigger's "Vizier of Remedies takes persist's
    -- counter")
    Subtract Natural.Natural
  | -- | CR 107.1a: half, rounded down. ZERO where the count is one, which removes the event.
    Halve
  | -- | CR 614.1a: this many "instead", whatever the count, read as AddMore's, floored at zero.
    Exactly Quantity.Quantity
  deriving (Eq, Ord, Show)
