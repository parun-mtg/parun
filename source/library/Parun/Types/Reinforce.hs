{-# LANGUAGE Safe #-}

module Parun.Types.Reinforce where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost

-- | The payload of Parun.Types.Keyword's Reinforce arm: CR 702.77a's "Reinforce
-- N--[cost]".
--
-- PARAMETRIC in the keyword for Parun.Types.Cycling's reason: the Cost can name
-- a Keyword and Keyword names this.
--
-- The amount is how many +1/+1 counters the minted ability puts on. Nothing is
-- "Reinforce X": N is the X announced as the ability is activated (CR 107.3a).
data Reinforce keyword = MkReinforce
  { amount :: Maybe Natural.Natural,
    cost :: Cost.Cost keyword
  }
  deriving (Eq, Ord, Show)
