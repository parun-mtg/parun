{-# LANGUAGE Safe #-}

module Parun.Codec.PayAny where

import qualified Parun.Codec.PaidResource as PaidResource
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | A bare object keyed by the record's field names, @linked@ defaulting to
-- False, @payer@ to CR 109.5's "you" and @upTo@ to no bound.
codec :: Codec.Codec PayAny.PayAny
codec =
  Fields.object $
    PayAny.MkPayAny
      <$> Fields.required "resource" PaidResource.codec PayAny.resource
      <*> Fields.required "slot" SlotName.codec PayAny.slot
      <*> Fields.defaulted "linked" False Common.boolean PayAny.linked
      <*> Fields.defaulted "payer" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec PayAny.payer
      <*> Fields.defaulted "upTo" Nothing (Common.maybe Quantity.codec) PayAny.upTo
