{-# LANGUAGE Safe #-}

module Parun.Types.StartingLifeChange where

import qualified Numeric.Natural as Natural

-- | CR 103.4: how a card changes a starting life total.
data StartingLifeChange
  = -- | CR 103.4: it is increased by this much.
    IncreasedBy Natural.Natural
  | -- | CR 103.4: it is this, whatever the game would have set it to.
    SetTo Natural.Natural
  deriving (Eq, Ord, Show)
