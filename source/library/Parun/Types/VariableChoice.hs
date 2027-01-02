{-# LANGUAGE Safe #-}

module Parun.Types.VariableChoice where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural

-- | CR 107.3: whose the value of a spell's X is, for the cost CR 601.2b's
-- announcement settles on.
data VariableChoice
  = -- | CR 107.3a: the controller chooses and announces X.
    Announced
  | -- | CR 107.3b: no cost paid includes X, so this is the only legal X: 0 unless the cost says what X is.
    FixedAt Natural.Natural
  | -- | CR 107.3c: the values the spell's text can define X as, one per choice made before X.
    Defined (Set.Set Natural.Natural)
  deriving (Eq, Ord, Show)
