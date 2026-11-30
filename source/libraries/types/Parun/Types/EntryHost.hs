{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.EntryHost where

import qualified Data.Data as Data
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | What the effect putting an Aura onto the battlefield says it enters
-- attached to (CR 303.4f, 303.4i).
data EntryHost
  = -- | CR 303.4i: the object the slot names (Preston Garvey, Minuteman).
    Specified SlotName.SlotName
  | -- | CR 303.4f: a host among those this matches as well as the Aura's
    -- enchant ability, picked at random (Infectious Rage) or by the player
    -- named (Takklemaggot), by default the one it enters under (Nomad Mythmaker).
    Chosen CardSelection.CardSelection (Maybe PlayerRef.PlayerRef) (Filter.Filter Keyword.Keyword)
  deriving (Data.Data, Eq, Ord, Show)
