{-# LANGUAGE Safe #-}

module Parun.Types.NeededAt where

-- | When in a mana ability's activation a permanent it counts on must still be there.
data NeededAt
  = -- | CR 601.2f / 602.2b: as it is begun, its total cost being locked in then.
    Beginning
  | -- | CR 106.12a / 106.12b: as it resolves, its mana being made then.
    Resolving
  deriving (Bounded, Enum, Eq, Ord, Show)
