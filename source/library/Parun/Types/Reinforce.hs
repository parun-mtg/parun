{-# LANGUAGE Safe #-}

module Parun.Types.Reinforce where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost

-- | The payload of Parun.Types.Keyword's Reinforce arm (CR 702.77a). A Nothing
-- amount is "Reinforce X", N the X announced as the ability is activated
-- (CR 107.3a).
data Reinforce keyword = MkReinforce
  { amount :: Maybe Natural.Natural,
    cost :: Cost.Cost keyword
  }
  deriving (Eq, Ord, Show)
