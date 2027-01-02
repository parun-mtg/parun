{-# LANGUAGE Safe #-}

module Parun.Codec.EntersTrigger where

import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntersTrigger as EntersTrigger

-- | A bare object keyed by the record's field names. The fields of
-- EntersTrigger.defaultValue write no key.
codec :: Codec.Codec EntersTrigger.EntersTrigger
codec =
  Fields.object $
    EntersTrigger.MkEntersTrigger
      <$> Fields.defaulted "permanent" (EntersTrigger.permanent EntersTrigger.defaultValue) ActingPermanent.codec EntersTrigger.permanent
      <*> Fields.defaulted "batching" (EntersTrigger.batching EntersTrigger.defaultValue) Batching.codec EntersTrigger.batching
      <*> Fields.defaulted "excluding" (EntersTrigger.excluding EntersTrigger.defaultValue) (Common.set Zone.codec) EntersTrigger.excluding
      <*> Fields.defaulted "created" (EntersTrigger.created EntersTrigger.defaultValue) Common.boolean EntersTrigger.created
      <*> Fields.defaulted "transformed" (EntersTrigger.transformed EntersTrigger.defaultValue) Common.boolean EntersTrigger.transformed
