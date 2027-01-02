{-# LANGUAGE Safe #-}

module Parun.Types.CopyDomain where

import qualified Data.Text as Text
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | Where a Parun.Types.AsCopy finds the object, or the card of the Oracle reference, it copies.
data CopyDomain
  = -- | CR 707.5: every object in this zone, every player's alike.
    InZone Zone.Zone
  | -- | CR 607.2a / 702.167c: the cards in exile linked to the source.
    InPile ExiledPile.ExiledPile
  | -- | CR 608.2h / 707.2: the object an installing resolution's slot names, last known if it left.
    InSlot SlotName.SlotName
  | -- | CR 710.1b: the source's own alternative half, which it need not be flipped for (Curse of the Fire Penguin).
    FlipHalf
  | -- | CR 108.1 / 707.2: the card the Oracle reference gives this name.
    Named CardName.CardName
  | -- | CR 108.1 / 707.2: a card of the Oracle reference at random, legal or restricted in the format of this name.
    AtRandom Text.Text
  deriving (Eq, Ord, Show)
