{-# LANGUAGE Safe #-}

module Parun.Types.CopyDomain where

import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | Where a Parun.Types.AsCopy choice looks for the object to copy.
data CopyDomain
  = -- | CR 707.5: every object in this zone, every player's alike.
    InZone Zone.Zone
  | -- | CR 607.2a / 702.167c: the cards in exile linked to the source.
    InPile ExiledPile.ExiledPile
  | -- | CR 608.2h / 707.2: the object an installing resolution's slot names, last known if it left.
    InSlot SlotName.SlotName
  | -- | CR 710.1b: the source's own alternative half, which it need not be flipped for (Curse of the Fire Penguin).
    FlipHalf
  deriving (Eq, Ord, Show)
