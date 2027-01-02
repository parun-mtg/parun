{-# LANGUAGE Safe #-}

module Parun.Codec.RollDie where

import qualified Parun.Codec.DiceReading as DiceReading
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.RollExtreme as RollExtreme
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RollDie as RollDie

-- | A bare object keyed by the record's field names. `sides` and `slot` are
-- required: a die with no stated size is not one CR 706.1a can describe, and a
-- roll nothing reads has no observable outcome. Every other key is elided at
-- its default, one die rolled by the controller.
codec :: Codec.Codec RollDie.RollDie
codec =
  Fields.object $
    RollDie.MkRollDie
      <$> Fields.required "sides" Common.natural RollDie.sides
      <*> Fields.defaulted "count" RollDie.defaultCount Quantity.codec RollDie.count
      <*> Fields.defaulted "keep" Nothing (Common.maybe Common.natural) RollDie.keep
      <*> Fields.defaulted "modifier" Nothing (Common.maybe Quantity.codec) RollDie.modifier
      <*> Fields.defaulted "reading" RollDie.defaultReading DiceReading.codec RollDie.reading
      <*> Fields.required "slot" SlotName.codec RollDie.slot
      <*> Fields.defaulted "other" Nothing (Common.maybe SlotName.codec) RollDie.other
      <*> Fields.defaulted "roller" RollDie.defaultRoller PlayerRef.codec RollDie.roller
      <*> Fields.defaulted "extreme" Nothing (Common.maybe RollExtreme.codec) RollDie.extreme
      <*> Fields.defaulted "store" Nothing (Common.maybe SlotName.codec) RollDie.store
      <*> Fields.defaulted "emptying" False Common.boolean RollDie.emptying
      <*> Fields.defaulted "natural" Nothing (Common.maybe SlotName.codec) RollDie.natural
