{-# LANGUAGE Safe #-}

module Parun.Types.OrElseLoop where

import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2f: an either-or announced and performed once for each object a slot names.
data OrElseLoop = MkOrElseLoop
  { -- | The slot naming the members, read once before the first choice.
    members :: SlotName.SlotName,
    -- | The slot for the member being considered, a definition and not a target (CR 115.10a).
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
