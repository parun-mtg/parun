{-# LANGUAGE ApplicativeDo #-}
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
codec effectCodec = Fields.object $ do
  duration <- Fields.required "duration" Duration.codec NextDamageInstance.duration
  kind <- Fields.defaulted "kind" Nothing (Common.maybe DamageKind.codec) NextDamageInstance.kind
  ref <- Fields.defaulted "ref" Nothing (Common.maybe ObjectRef.codec) NextDamageInstance.ref
  whatRecipient <- Fields.defaulted "whatRecipient" Nothing (Common.maybe (Filter.codec Keyword.codec)) NextDamageInstance.whatRecipient
  whoRecipient <- Fields.defaulted "whoRecipient" Nothing (Common.maybe PlayerRelation.codec) NextDamageInstance.whoRecipient
  direction <- Fields.defaulted "direction" DamageDirection.Type.DealtTo DamageDirection.codec NextDamageInstance.direction
  chosenSource <- Fields.defaulted "chosenSource" Nothing (Common.maybe (Filter.codec Keyword.codec)) NextDamageInstance.chosenSource
  whatSource <- Fields.defaulted "whatSource" (Filter.And []) (Filter.codec Keyword.codec) NextDamageInstance.whatSource
  riders <- Fields.defaulted "riders" Seq.empty (Common.seq effectCodec) NextDamageInstance.riders
  outcome <- Fields.defaulted "outcome" NextDamageOutcome.Type.Prevented NextDamageOutcome.codec NextDamageInstance.outcome
  pure
    NextDamageInstance.MkNextDamageInstance
      { NextDamageInstance.duration = duration,
        NextDamageInstance.kind = kind,
        NextDamageInstance.ref = ref,
        NextDamageInstance.whatRecipient = whatRecipient,
        NextDamageInstance.whoRecipient = whoRecipient,
        NextDamageInstance.direction = direction,
        NextDamageInstance.chosenSource = chosenSource,
        NextDamageInstance.whatSource = whatSource,
        NextDamageInstance.riders = riders,
        NextDamageInstance.outcome = outcome
      }
