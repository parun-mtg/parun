{-# LANGUAGE Safe #-}

module Parun.Types.RoomHalf where

-- | CR 709.5c: which half of a permanent with a shared type line an unlocked
-- designation names. A POSITION, since the designation stays the permanent's
-- own when a copy effect changes which card's halves it has.
data RoomHalf
  = LeftHalf
  | RightHalf
  deriving (Bounded, Enum, Eq, Ord, Show)
