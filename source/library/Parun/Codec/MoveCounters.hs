{-# LANGUAGE Safe #-}

module Parun.Codec.MoveCounters where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.MovedKinds as MovedKinds
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MovedKinds as MovedKinds.Type
import qualified Parun.Types.Quantity as Quantity

-- | A bare object keyed by the record's field names. `kinds` defaults to one
-- kind the player picks and a count of one, "move a counter", and `slot` and
-- `becoming` to Nothing.
codec :: Codec.Codec MoveCounters.MoveCounters
codec =
  Fields.object $
    MoveCounters.MkMoveCounters
      <$> Fields.required "from" ObjectRef.codec MoveCounters.from
      <*> Fields.defaulted "kinds" (MovedKinds.Type.Chosen (Quantity.Literal 1)) MovedKinds.codec MoveCounters.kinds
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) MoveCounters.slot
      <*> Fields.defaulted "becoming" Nothing (Common.maybe (CounterKind.codec Keyword.codec)) MoveCounters.becoming
      <*> Fields.required "to" ObjectRef.codec MoveCounters.to
