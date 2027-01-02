{-# LANGUAGE Safe #-}

module Parun.Types.EntryHost where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | What the effect putting an Aura onto the battlefield says it enters
-- attached to (CR 303.4f, 303.4i).
data EntryHost
  = -- | CR 303.4i: what the slot names, and for True even if it can't legally be attached there.
    Specified Bool SlotName.SlotName
  | -- | CR 303.4f: a matching host, picked at random or by this player (Nothing: its controller).
    Chosen CardSelection.CardSelection (Maybe PlayerRef.PlayerRef) (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
