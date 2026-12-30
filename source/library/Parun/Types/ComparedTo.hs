{-# LANGUAGE Safe #-}

module Parun.Types.ComparedTo where

import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Quantity as Quantity

-- | One comparison whose measured side is the event's own amount, so only the
-- threshold is written (Parun.Types.DamagePattern's `whatAmount`).
data ComparedTo = MkComparedTo
  { comparison :: Comparison.Comparison,
    threshold :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
