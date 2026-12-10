{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.SlotStep where

import qualified Parun.Codec.KindStep as KindStep
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SlotStep as SlotStep

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by either Parun.Codec.AnotherCounter arm.
codec :: Codec.Codec SlotStep.SlotStep
codec = Fields.object $ do
  slot <- Fields.required "slot" SlotName.codec SlotStep.slot
  step <- Fields.required "step" KindStep.codec SlotStep.step
  pure SlotStep.MkSlotStep {SlotStep.slot = slot, SlotStep.step = step}
