{-# LANGUAGE Safe #-}

module Parun.Codec.LaterPayment where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Uses as Uses
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Uses as Uses.Type

codec :: (Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (LaterPayment.LaterPayment effect)
codec effect =
  Fields.object $
    LaterPayment.MkLaterPayment
      <$> Fields.required "duration" Duration.codec LaterPayment.duration
      <*> Fields.required "cost" (Cost.codec Keyword.codec) LaterPayment.cost
      <*> Fields.defaulted "payer" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec LaterPayment.payer
      <*> Fields.required "effects" (Common.seq effect) LaterPayment.effects
      <*> Fields.defaulted "uses" Uses.Type.Unlimited Uses.codec LaterPayment.uses
