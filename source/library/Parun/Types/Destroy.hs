{-# LANGUAGE Safe #-}

module Parun.Types.Destroy where

import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Destroy arm, with three independent
-- back-references for a later effect of the same resolution, each absent where
-- the destruction is not looked back at in that way.
--
-- `slot` holds the count of what CR 701.8 actually destroyed, read as
-- Quantity.InSlot (Builder's Bane).
--
-- `buried` holds the CR 400.7 incarnations the destruction minted in a
-- graveyard, never the permanents destroyed (Come Back Wrong).
--
-- `permanents` holds the permanents destroyed, under the ids they held on the
-- battlefield (Rampage of the Clans' "for each permanent destroyed this way,
-- its controller ..."), read off CR 608.2h's last known information. `buried`
-- cannot answer that: CR 108.4a gives a card in a graveyard its owner, a
-- different player whenever the permanent was stolen. Its Died reading keeps
-- only the permanents a graveyard received, each once (Reign of Terror; CR
-- 713.8e).
data Destroy = MkDestroy
  { ref :: ObjectRef.ObjectRef,
    regenerability :: Regenerability.Regenerability,
    slot :: Maybe SlotName.SlotName,
    buried :: Maybe SlotName.SlotName,
    permanents :: Maybe DestroyedPermanents.DestroyedPermanents
  }
  deriving (Eq, Ord, Show)
