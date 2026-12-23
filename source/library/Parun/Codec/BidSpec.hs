{-# LANGUAGE Safe #-}

module Parun.Codec.BidSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Bid as Bid
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Bid" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      Bid.codec
      (Bid.MkBid (Quantity.Literal 0) (PlayerRef.Relative PlayerRelation.AnyPlayer) (SlotName.MkSlotName (Text.pack "bid")) (SlotName.MkSlotName (Text.pack "bidder")))
      " {\"opening\":{\"type\":\"Literal\",\"value\":0},\"bidders\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"highBid\":\"bid\",\"highBidder\":\"bidder\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Bid.codec
