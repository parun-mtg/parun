{-# LANGUAGE Safe #-}

module Parun.Codec.NextDamageInstance where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DamageDirection as DamageDirection
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DamageDirection as DamageDirection.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome.Type

-- | A bare object keyed by the record's field names, as
-- Parun.Codec.PreventAllDamage writes the unbounded shield's.
--
-- The effect codec is a PARAMETER rather than an import, for
-- Parun.Codec.PreventNextDamage's reason.
--
-- @direction@ is 'Fields.defaulted' to DealtTo, as Parun.Codec.PreventAllDamage
-- defaults it, and @chosenSource@ and @whatSource@ as it defaults them; @ref@
-- and the recipient description are 'Fields.defaulted' to Nothing, as
-- Parun.Codec.PreventNextDamage writes them. @duration@ is required.
codec ::
  (Typeable.Typeable effect, Eq effect) =>
  Codec.Codec effect ->
  Codec.Codec (NextDamageInstance.NextDamageInstance effect)
codec effectCodec =
  Fields.object $
    NextDamageInstance.MkNextDamageInstance
      <$> Fields.required "duration" Duration.codec NextDamageInstance.duration
      <*> Fields.defaulted "kind" Nothing (Common.maybe DamageKind.codec) NextDamageInstance.kind
      <*> Fields.defaulted "ref" Nothing (Common.maybe ObjectRef.codec) NextDamageInstance.ref
      <*> Fields.defaulted "whatRecipient" Nothing (Common.maybe (Filter.codec Keyword.codec)) NextDamageInstance.whatRecipient
      <*> Fields.defaulted "whoRecipient" Nothing (Common.maybe PlayerRelation.codec) NextDamageInstance.whoRecipient
      <*> Fields.defaulted "direction" DamageDirection.Type.DealtTo DamageDirection.codec NextDamageInstance.direction
      <*> Fields.defaulted "chosenSource" Nothing (Common.maybe (Filter.codec Keyword.codec)) NextDamageInstance.chosenSource
      <*> Fields.defaulted "whatSource" (Filter.And []) (Filter.codec Keyword.codec) NextDamageInstance.whatSource
      <*> Fields.defaulted "riders" Seq.empty (Common.seq effectCodec) NextDamageInstance.riders
      <*> Fields.defaulted "outcome" NextDamageOutcome.Type.Prevented NextDamageOutcome.codec NextDamageInstance.outcome
