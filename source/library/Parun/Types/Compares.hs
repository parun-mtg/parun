{-# LANGUAGE Safe #-}

module Parun.Types.Compares where

import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Quantity as Quantity

-- | One comparison: the measured Quantity relates thus to the threshold,
-- AtLeast meaning the measured side is at least the threshold. Both sides are
-- evaluated against the same object and view.
data Compares = MkCompares
  { measured :: Quantity.Quantity,
    comparison :: Comparison.Comparison,
    threshold :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
