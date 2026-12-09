{-# LANGUAGE Safe #-}

module Parun.Types.Reinforce where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost

-- | The payload of Parun.Types.Keyword's Reinforce arm (#1305): CR 702.77a's
-- "Reinforce N--[cost]".
--
-- PARAMETRIC in the keyword for Parun.Types.Cycling's reason: the Cost can name a
-- Keyword and Keyword names this. Only @Reinforce Keyword.Keyword@ is ever
-- written.
--
-- The two fields are independent halves of the printing: the cost is what is
-- paid, and the amount is how many +1/+1 counters the minted ability puts on.
-- Nothing is "Reinforce X" (Swell of Courage): N is the X announced as the
-- ability is activated (CR 107.3a), bloodthirst X's spelling.
data Reinforce keyword = MkReinforce
  { amount :: Maybe Natural.Natural,
    cost :: Cost.Cost keyword
  }
  deriving (Eq, Ord, Show)
