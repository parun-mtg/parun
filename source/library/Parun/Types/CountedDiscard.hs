{-# LANGUAGE Safe #-}

module Parun.Types.CountedDiscard where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.9b's discard: EVERY player the reference names discards this many
-- cards, each choosing their own, in CR 101.4's order.
data CountedDiscard = MkCountedDiscard
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    -- | Where the discarded cards are bound, by their new ids (CR 400.7), never those in hand.
    --
    -- Bound wherever the card wound up, CR 614 redirects included; CR 400.7j
    -- decides whether a reader can FIND it
    -- (data/scenarios/zone-change/cr-400-7j-a-land-discarded-into-exile-still-returns-psychic-miasma-to-its-owner-.json).
    discarded :: Maybe SlotName.SlotName,
    -- | CR 701.20a / 701.9c: each card is revealed as it is discarded.
    revealed :: Bool
  }
  deriving (Eq, Ord, Show)
