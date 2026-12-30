{-# LANGUAGE Safe #-}

module Parun.Types.RoomIndex where

import qualified Numeric.Natural as Natural

-- | CR 309.4: which room of a dungeon card, counted from the topmost. The
-- ordinal is the only identifier, since CR 309.4b makes room names flavor text.
newtype RoomIndex = MkRoomIndex
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | CR 309.4a: the topmost room, where a venture marker starts.
topmost :: RoomIndex
topmost = MkRoomIndex 0
