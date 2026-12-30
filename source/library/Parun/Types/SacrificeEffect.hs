{-# LANGUAGE Safe #-}

module Parun.Types.SacrificeEffect where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Sacrifice arm (CR 701.21): the
-- permanents its ObjectRef names, where the cost, Parun.Types.Sacrifice, counts
-- ones its payer chooses.
data SacrificeEffect = MkSacrificeEffect
  { -- | The permanents sacrificed, a filtered sweep of the battlefield included.
    ref :: ObjectRef.ObjectRef,
    -- | CR 701.21a: whom the printed sentence addresses.
    sacrificer :: Sacrificer.Sacrificer,
    -- | Where the count ACTUALLY sacrificed is bound, for a later effect's Quantity.InSlot.
    sacrificed :: Maybe SlotName.SlotName,
    -- | Where the PERMANENTS sacrificed are bound, under their battlefield ids (CR 608.2h).
    permanents :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
