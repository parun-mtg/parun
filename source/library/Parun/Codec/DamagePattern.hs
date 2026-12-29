{-# LANGUAGE Safe #-}

module Parun.Codec.DamagePattern where

import qualified Parun.Codec.ComparedTo as ComparedTo
import qualified Parun.Codec.ControllerRelation as ControllerRelation
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 615.10's "if A SOURCE would deal damage" names no source in particular,
-- which is what a pattern that says nothing about the source means -- the
-- trivial predicate, as for ZoneChangePattern.whatObject.
defaultWhatSource :: Filter.Filter Keyword.Keyword
defaultWhatSource = Filter.And []

-- | `whichRecipient` and `whichSource` are runtime-only, baked as a shield is
-- created (CR 615.7, 609.7a), but this codec is structural over the record and
-- so accepts them from card JSON. A corpus lint keeps the pool honest instead,
-- as for PhasePattern's Among.
--
-- `whatRecipient` and `whoRecipient` are authored and need no such lint: they
-- DESCRIBE the recipient rather than naming one. `boundRecipient` is authored
-- too: it names a SLOT (CR 601.2c), which Resolve bakes into `whichRecipient`.
codec :: Codec.Codec DamagePattern.DamagePattern
codec =
  Fields.object $
    DamagePattern.MkDamagePattern
      <$> Fields.defaulted "whichKind" Nothing (Common.maybe DamageKind.codec) DamagePattern.whichKind
      <*> Fields.defaulted "whatSource" defaultWhatSource (Filter.codec Keyword.codec) DamagePattern.whatSource
      <*> Fields.defaulted "whatRecipient" Nothing (Common.maybe (Filter.codec Keyword.codec)) DamagePattern.whatRecipient
      <*> Fields.defaulted "whoRecipient" Nothing (Common.maybe ControllerRelation.codec) DamagePattern.whoRecipient
      <*> Fields.defaulted "whichRecipient" Nothing (Common.maybe Recipient.codec) DamagePattern.whichRecipient
      <*> Fields.defaulted "whichSource" Nothing (Common.maybe ObjectId.codec) DamagePattern.whichSource
      <*> Fields.defaulted "boundRecipient" Nothing (Common.maybe SlotName.codec) DamagePattern.boundRecipient
      <*> Fields.defaulted "whatAmount" Nothing (Common.maybe ComparedTo.codec) DamagePattern.whatAmount
