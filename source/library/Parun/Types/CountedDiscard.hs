{-# LANGUAGE Safe #-}

module Parun.Types.CountedDiscard where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.9b's discard: EVERY player the reference names discards this many
-- cards, each choosing their own, in CR 101.4's order. Mind Rot's "target player
-- discards two cards" at one seat; Tinybones Joins Up's "any number of target
-- players each discard a card" and Noxious Toad's "each opponent discards a
-- card" at several.
--
-- A PlayerRef, Parun.Types.AnyNumberDiscard's `player`: "each opponent" is no
-- slot a card can declare.
data CountedDiscard = MkCountedDiscard
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    -- | Where the CARDS this discard moved are written, for a later effect of
    -- the same resolution to look back at (Psychic Miasma; CR 701.70a). The CR
    -- 400.7 incarnations the discard funnel MINTED, never the ids the cards had
    -- in the hand.
    --
    -- Bound wherever the card wound up, CR 614 redirects included; CR 400.7j
    -- decides whether a reader can FIND it. Parun.Types.Scope's OverBound is
    -- that reader, and Parun.ZoneChangeSpec's Psychic Miasma leg under Rest in
    -- Peace proves a redirected discard still answers.
    discarded :: Maybe SlotName.SlotName,
    -- | CR 701.20a / 701.9c: each card is revealed as it is discarded.
    revealed :: Bool
  }
  deriving (Eq, Ord, Show)
