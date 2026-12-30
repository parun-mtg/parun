{-# LANGUAGE Safe #-}

module Parun.Types.VariableChoice where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural

-- | CR 107.3: whose the value of a spell's X is, for the cost CR 601.2b's
-- announcement settles on.
data VariableChoice
  = -- | CR 107.3a: the controller chooses and announces X.
    Announced
  | -- | CR 107.3b: no cost paid includes X, so 0 is the only legal X.
    FixedAtZero
  | -- | CR 107.3c: the values the spell's text can define X as, one per choice made before X.
    Defined (Set.Set Natural.Natural)
  deriving (Eq, Ord, Show)
