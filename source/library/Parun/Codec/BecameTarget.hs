{-# LANGUAGE Safe #-}

module Parun.Codec.BecameTarget where

import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecameTarget as BecameTarget

-- | A bare object keyed by the record's field names. Runtime-only: GameEvent
-- serialises transcripts, never card data.
codec :: Codec.Codec BecameTarget.BecameTarget
codec =
  Fields.object $
    BecameTarget.MkBecameTarget
      <$> Fields.required "targeted" Recipient.codec BecameTarget.targeted
      <*> Fields.required "source" ObjectId.codec BecameTarget.source
      <*> Fields.required "kind" StackObjectKind.codec BecameTarget.kind
      <*> Fields.required "controller" PlayerId.codec BecameTarget.controller
      <*> Fields.defaulted "keyword" Nothing (Common.maybe KeywordFamily.codec) BecameTarget.keyword
      <*> Fields.defaulted "changedBy" Nothing (Common.maybe ObjectId.codec) BecameTarget.changedBy
      <*> Fields.defaulted "chosen" True Common.boolean BecameTarget.chosen
