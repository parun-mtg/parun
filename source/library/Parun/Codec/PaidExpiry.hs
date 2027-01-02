{-# LANGUAGE Safe #-}

module Parun.Codec.PaidExpiry where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.EventExpiry as EventExpiry
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PaidExpiry as PaidExpiry

-- | A bare object keyed by the record's field names, Parun.Codec.While's shape.
codec :: Codec.Codec PaidExpiry.PaidExpiry
codec =
  Fields.object $
    PaidExpiry.MkPaidExpiry
      <$> Fields.required "player" PlayerId.codec PaidExpiry.player
      <*> Fields.defaulted "cost" Nothing (Common.maybe (Cost.codec Keyword.codec)) PaidExpiry.cost
      <*> Fields.required "resolution" ObjectId.codec PaidExpiry.resolution
      <*> Fields.defaulted "orEvent" Nothing (Common.maybe EventExpiry.codec) PaidExpiry.orEvent
