{-# LANGUAGE Safe #-}

module Parun.Types.AbCount where

import qualified Numeric.Natural as Natural

-- | `parun ab`'s deals by how the change did in them.
data AbCount = MkAbCount
  { -- | Won by the change in both seats.
    won :: !Natural.Natural,
    -- | Lost by the change in both seats.
    lost :: !Natural.Natural,
    -- | Finished both times, any other way.
    split :: !Natural.Natural,
    -- | A game of it failed.
    failed :: !Natural.Natural
  }
  deriving (Eq, Show)
