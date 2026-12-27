{-# LANGUAGE Safe #-}

module Parun.Codec.AffectedBy where

import qualified Data.Set as Set
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.Layer as Layer
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.RuleChange as RuleChange
import qualified Parun.Codec.StepOfSeats as StepOfSeats
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AffectedBy as AffectedBy

codec :: Codec.Codec AffectedBy.AffectedBy
codec =
  Fields.object $
    AffectedBy.MkAffectedBy
      <$> Fields.defaulted "source" Nothing (Common.maybe ObjectId.codec) AffectedBy.source
      <*> Fields.defaulted "name" Nothing (Common.maybe CardName.codec) AffectedBy.name
      <*> Fields.defaulted "layers" Set.empty (Common.set Layer.codec) AffectedBy.layers
      <*> Fields.defaulted "rules" Set.empty (Common.set RuleChange.codec) AffectedBy.rules
      <*> Fields.defaulted "triggers" Set.empty (Common.set (Common.maybe StepOfSeats.codec)) AffectedBy.triggers
      <*> Fields.defaulted "expiry" Nothing (Common.maybe Expiry.codec) AffectedBy.expiry
