{-# LANGUAGE Safe #-}

module Parun.Codec.ActiveEvasion where

import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActiveEvasion as ActiveEvasion

codec :: Codec.Codec ActiveEvasion.ActiveEvasion
codec =
  Fields.object $
    ActiveEvasion.MkActiveEvasion
      <$> Fields.required "source" ObjectId.codec ActiveEvasion.source
      <*> Fields.required "controller" PlayerId.codec ActiveEvasion.controller
      <*> Fields.required "timestamp" Timestamp.codec ActiveEvasion.timestamp
      <*> Fields.required "expiry" Expiry.codec ActiveEvasion.expiry
      <*> Fields.required "affected" (Filter.codec Keyword.codec) ActiveEvasion.affected
      <*> Fields.required "blockers" (Filter.codec Keyword.codec) ActiveEvasion.blockers
      <*> Fields.defaulted "allowed" 0 Common.natural ActiveEvasion.allowed
