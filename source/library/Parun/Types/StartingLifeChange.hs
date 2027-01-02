{-# LANGUAGE Safe #-}

module Parun.Types.StartingLifeChange where

import qualified Numeric.Natural as Natural

-- | CR 103.4: how a card changes a starting life total.
newtype StartingLifeChange
  = -- | CR 103.4: it is increased by this much.
    IncreasedBy Natural.Natural
  deriving (Eq, Ord, Show)
