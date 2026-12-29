{-# LANGUAGE Safe #-}

module Parun.Types.ClauseIndex where

import qualified Numeric.Natural as Natural

-- | CR 608.2e: a clause inside a single mode, referenced by its ORDINAL within
-- it, which is the order the controller follows (CR 608.2c). A newtype so
-- that it cannot be swapped with a Parun.Types.ModeIndex, which a prompt
-- naming a gated clause carries too.
newtype ClauseIndex = MkClauseIndex
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
