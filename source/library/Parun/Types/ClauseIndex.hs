{-# LANGUAGE Safe #-}

module Parun.Types.ClauseIndex where

import qualified Numeric.Natural as Natural

-- | CR 608.2e: a clause inside a single mode, by its ordinal within it (CR 608.2c).
newtype ClauseIndex = MkClauseIndex
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
