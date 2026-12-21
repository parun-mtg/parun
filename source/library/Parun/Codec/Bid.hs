{-# LANGUAGE Safe #-}

module Parun.Codec.Bid where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Bid as Bid

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's Bid arm.
codec :: Codec.Codec Bid.Bid
codec =
  Fields.object $
    Bid.MkBid
      <$> Fields.required "opening" Quantity.codec Bid.opening
      <*> Fields.required "bidders" PlayerRef.codec Bid.bidders
      <*> Fields.required "highBid" SlotName.codec Bid.highBid
      <*> Fields.required "highBidder" SlotName.codec Bid.highBidder
