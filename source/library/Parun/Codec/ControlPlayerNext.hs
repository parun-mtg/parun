{-# LANGUAGE Safe #-}

module Parun.Codec.ControlPlayerNext where

import qualified Parun.Codec.ControlSpan as ControlSpan
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | An object keyed by the record's field names. `decider` elided is "you",
-- the effect's controller (CR 109.5).
codec :: Codec.Codec ControlPlayerNext.ControlPlayerNext
codec =
  Fields.object $
    ControlPlayerNext.MkControlPlayerNext
      <$> Fields.required "slot" SlotName.codec ControlPlayerNext.slot
      <*> Fields.required "during" ControlSpan.codec ControlPlayerNext.during
      <*> Fields.defaulted "decider" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec ControlPlayerNext.decider
