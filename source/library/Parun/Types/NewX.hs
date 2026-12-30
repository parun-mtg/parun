{-# LANGUAGE Safe #-}

module Parun.Types.NewX where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Quantity as Quantity

-- | What Parun.Types.SetX makes an announced X (CR 107.3a).
data NewX
  = -- | This quantity.
    Becomes Quantity.Quantity
  | -- | The object's X as the instruction applies, times this (Unbound Flourishing).
    Multiplied Natural.Natural
  deriving (Eq, Ord, Show)

-- | The quantities a NewX carries.
quantities :: NewX -> [Quantity.Quantity]
quantities newX = case newX of
  Becomes quantity -> [quantity]
  Multiplied _ -> []
