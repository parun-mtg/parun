{-# LANGUAGE Safe #-}

module Parun.Types.CostAnswer where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ManaCost as ManaCost

-- | What a player answered a cost an effect asked of them.
data CostAnswer
  = -- | CR 118.3: they paid, spending this much mana.
    Paid Natural.Natural
  | -- | CR 118.12: they did not pay an optional cost of this mana and nothing else.
    Declined ManaCost.ManaCost
  deriving (Eq, Ord, Show)
