{-# LANGUAGE Safe #-}

module Parun.Types.MoveMana where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 106.13: the players `from` names lose all their unspent mana, and the
-- players `to` names add it; with no `to` it is simply lost.
--
-- Whole units cross, with their production tags, retention, restrictions and
-- riders: counting the types and adding that much would launder them.
data MoveMana = MkMoveMana
  { from :: PlayerRef.PlayerRef,
    to :: Maybe PlayerRef.PlayerRef,
    -- | The slot for how much mana `from` lost, for a later effect to read.
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
