{-# LANGUAGE Safe #-}

module Parun.Codec.ForEachNumber where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.PayGate as PayGate
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ForEachNumber as ForEachNumber

-- | A bare object keyed by the record's field names, the structural ones
-- required, as Parun.Codec.ForEach's are, and `payGate` defaulting to Nothing
-- as it does there. The effect codec is a parameter for that module's reason.
codec ::
  (Typeable.Typeable effect) =>
  Codec.Codec effect ->
  Codec.Codec (ForEachNumber.ForEachNumber effect)
codec effectCodec =
  Fields.object $
    ForEachNumber.MkForEachNumber
      <$> Fields.required "upTo" Quantity.codec ForEachNumber.upTo
      <*> Fields.required "slot" SlotName.codec ForEachNumber.slot
      <*> Fields.required "body" (Common.seq effectCodec) ForEachNumber.body
      <*> Fields.defaulted "payGate" Nothing (Common.maybe PayGate.codec) ForEachNumber.payGate
      <*> Fields.defaulted "individually" False Common.boolean ForEachNumber.individually
