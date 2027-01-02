{-# LANGUAGE Safe #-}

module Parun.Codec.AsCopy where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CopyClause as CopyClause
import qualified Parun.Codec.CopyDomain as CopyDomain
import qualified Parun.Codec.CopyRecipient as CopyRecipient
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.CopyDomain as CopyDomain.Type
import qualified Parun.Types.CopyRecipient as CopyRecipient.Type
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names. Every key but the
-- eligible filter is defaulted, so a plain Clone writes the filter alone:
-- @among@ to the battlefield, @duration@ to Nothing, @recipient@ to the
-- entering object and @optional@ to the printed "may"; a printed "choose"
-- (Metamorphic Alteration) or a mandatory "enter as a copy" (Essence of the
-- Wild) writes False.
codec :: (Typeable.Typeable ability, Eq ability, Typeable.Typeable effect, Eq effect) => Codec.Codec ability -> Codec.Codec effect -> Codec.Codec (AsCopy.AsCopy ability effect)
codec abilityCodec effectCodec =
  Fields.object $
    AsCopy.MkAsCopy
      <$> Fields.required "eligible" (Filter.codec Keyword.codec) AsCopy.eligible
      <*> Fields.defaulted "count" (Quantity.Type.Literal 1) Quantity.codec AsCopy.count
      <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) AsCopy.amount
      <*> Fields.defaulted "clauses" [] (Common.list (CopyClause.codec abilityCodec)) AsCopy.clauses
      <*> Fields.defaulted "tapped" False Common.boolean AsCopy.tapped
      <*> Fields.defaulted "whenYouDo" Seq.empty (Common.seq effectCodec) AsCopy.whenYouDo
      <*> Fields.defaulted "among" (CopyDomain.Type.InZone Zone.Type.Battlefield) CopyDomain.codec AsCopy.among
      <*> Fields.defaulted "duration" Nothing (Common.maybe Duration.codec) AsCopy.duration
      <*> Fields.defaulted "recipient" CopyRecipient.Type.ThisObject CopyRecipient.codec AsCopy.recipient
      <*> Fields.defaulted "optional" True Common.boolean AsCopy.optional
