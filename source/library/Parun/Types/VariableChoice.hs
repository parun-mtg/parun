{-# LANGUAGE Safe #-}

module Parun.Types.VariableChoice where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural

-- | CR 107.3: whose the value of a spell's X is, for the cost CR 601.2b's
-- announcement settles on.
data VariableChoice
  = -- | CR 107.3a: the controller chooses and announces X.
    Announced
  | -- | CR 107.3b: paying neither the mana cost nor an alternative cost that
    -- includes X, so 0 is the only legal X.
    FixedAtZero
  | -- | CR 107.3c: the values the spell's text can define X as, one per choice
    -- its proposal makes before X (Spoils of War's opponent).
    Defined (Set.Set Natural.Natural)
  deriving (Eq, Ord, Show)
