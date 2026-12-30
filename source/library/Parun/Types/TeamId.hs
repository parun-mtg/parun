{-# LANGUAGE Safe #-}

module Parun.Types.TeamId where

import qualified Numeric.Natural as Natural

-- | CR 808.1: which team a player is on. An opaque index: rule 102.3 asks only
-- whether two players are on the same one.
newtype TeamId = MkTeamId
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
