{-# LANGUAGE Safe #-}

module Parun.Types.MoveMana where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's MoveMana arm (CR 106.13): the players
-- `from` names lose all their unspent mana, and the players `to` names add the
-- mana lost this way. With no `to` the mana is simply lost (Mana Short).
--
-- WHOLE UNITS cross, keeping each unit's production tags, retention,
-- restrictions and riders (CR 106.13), which "count the types and add that
-- much" would launder.
--
-- The two may name the same player (CR 106.13), an empty and a re-add of the
-- same units rather than a doubling.
data MoveMana = MkMoveMana
  { from :: PlayerRef.PlayerRef,
    to :: Maybe PlayerRef.PlayerRef,
    -- | Where to bind how much mana `from` lost, for a later effect's "the
    -- amount of mana that player lost this way" (Pygmy Hippo).
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
