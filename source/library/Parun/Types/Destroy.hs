{-# LANGUAGE Safe #-}

module Parun.Types.Destroy where

import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Destroy arm, with three independent
-- back-references for a later effect of the same resolution.
--
-- `slot` holds the count of what CR 701.8 actually destroyed, read as
-- Quantity.InSlot.
--
-- `buried` holds the CR 400.7 incarnations the destruction minted in a
-- graveyard, never the permanents destroyed.
--
-- `permanents` holds the permanents destroyed, under the ids they held on the
-- battlefield, read by last known information (CR 608.2h). `buried` cannot
-- answer for their controllers: CR 108.4a gives a card in a graveyard its
-- owner.
data Destroy = MkDestroy
  { ref :: ObjectRef.ObjectRef,
    regenerability :: Regenerability.Regenerability,
    slot :: Maybe SlotName.SlotName,
    buried :: Maybe SlotName.SlotName,
    permanents :: Maybe DestroyedPermanents.DestroyedPermanents
  }
  deriving (Eq, Ord, Show)
