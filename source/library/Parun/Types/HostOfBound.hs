{-# LANGUAGE Safe #-}

module Parun.Types.HostOfBound where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 303.4b / 301.5a / 608.2h: the object the one `slot` holds is attached
-- to, or was as that one left, by that id, when `filter` admits it.
data HostOfBound = MkHostOfBound
  { slot :: SlotName.SlotName,
    -- | What the host must be, by last known information once it has left; Nothing admits any.
    filter :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether a host that left before the slot's object did still counts (Pain for All's ruling).
    leftFirst :: Bool
  }
  deriving (Eq, Ord, Show)
