{-# LANGUAGE Safe #-}

module Parun.Codec.Specialize where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.SpecializeCondition as SpecializeCondition
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Specialize as Specialize

-- | A bare object keyed by the record's field names, Parun.Codec.Craft's shape.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Specialize.Specialize keyword)
codec keywordCodec =
  Fields.object $
    Specialize.MkSpecialize
      <$> Fields.required "cost" (Cost.codec keywordCodec) Specialize.cost
      <*> Fields.required "forms" (Common.keyedList (Common.keyValue Color.codec CardName.codec)) Specialize.forms
      <*> Fields.defaulted "condition" Nothing (Common.maybe SpecializeCondition.codec) Specialize.condition
      <*> Fields.defaulted "fromGraveyard" False Common.boolean Specialize.fromGraveyard
