{-# LANGUAGE Safe #-}

module Parun.Codec.ActOnPermanents where

import qualified Parun.Codec.CharacteristicPT as CharacteristicPT
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.EntryAct as EntryAct
import qualified Parun.Codec.EntryExtent as EntryExtent
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.EntryExtent as EntryExtentType

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464).
codec :: Codec.Codec ActOnPermanents.ActOnPermanents
codec =
  Fields.object $
    ActOnPermanents.MkActOnPermanents
      <$> Fields.required "filter" (Filter.codec Keyword.codec) ActOnPermanents.filter
      <*> Fields.required "kind" (Common.maybe (CounterKind.codec Keyword.codec)) ActOnPermanents.kind
      <*> Fields.required "each" Quantity.codec ActOnPermanents.each
      <*> Fields.required "act" EntryAct.codec ActOnPermanents.act
      <*> Fields.defaulted "extent" EntryExtentType.AnyNumber EntryExtent.codec ActOnPermanents.extent
      <*> Fields.defaulted "size" Nothing (Common.maybe CharacteristicPT.codec) ActOnPermanents.size
