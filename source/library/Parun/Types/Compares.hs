{-# LANGUAGE Safe #-}

module Parun.Types.Compares where

import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Quantity as Quantity

-- | One comparison: the measured Quantity relates thus to the threshold.
--
-- BOTH SIDES are a full Quantity, evaluated against the same object and view,
-- so a Quantity.Measure on either side reads the same object. Only the
-- Comparison is oriented, AtLeast meaning the measured side is at least the
-- threshold.
--
-- The field names are the wire format's keys, so a card file can't swap the two
-- Quantities unnoticed.
data Compares = MkCompares
  { measured :: Quantity.Quantity,
    comparison :: Comparison.Comparison,
    threshold :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
