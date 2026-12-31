{-# LANGUAGE Safe #-}

module Parun.Types.StartingHandSize where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Condition as Condition

-- | CR 103.5 / 315.5a: the starting hand size a card in the command zone gives its owner.
data StartingHandSize = MkStartingHandSize
  { size :: Natural.Natural,
    -- | What must hold as the hands are drawn; Nothing always does.
    condition :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
