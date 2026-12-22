{-# LANGUAGE Safe #-}

module Parun.Types.OrElseLoop where

import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2f: an either-or announced and performed once for each object a slot
-- names -- Hunted by The Family's "for each of them, that creature's controller
-- faces a villainous choice". Parun.Types.ForEach's loop over a choice of
-- clauses, which its body of effects cannot hold.
data OrElseLoop = MkOrElseLoop
  { -- | The slot naming the members, read once before the first choice.
    members :: SlotName.SlotName,
    -- | The name the member being considered is bound under, for the chooser and
    -- the branches to read. A definition, never a target (CR 115.10a).
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
