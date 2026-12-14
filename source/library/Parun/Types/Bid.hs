{-# LANGUAGE Safe #-}

module Parun.Types.Bid where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Bid arm (Illicit Auction): CR 109.5's
-- "you" opens at a bid, then each bidder in turn order may top the high bid
-- until it stands, and the outcome is bound for the instructions after it.
data Bid = MkBid
  { -- | The bid "you start the bidding with".
    opening :: Quantity.Quantity,
    -- | Who bids beside "you", who always does: every player (Illicit
    -- Auction) or one (Mages' Contest's "target spell's controller").
    bidders :: PlayerRef.PlayerRef,
    -- | Where the high bid is bound, as a number.
    highBid :: SlotName.SlotName,
    -- | Where the high bidder is bound, as a player.
    highBidder :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
