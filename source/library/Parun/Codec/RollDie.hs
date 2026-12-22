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

-- | A bare object keyed by the record's field names, the shape
-- Parun.Codec.AgainstSlot takes: `sides` and `slot` are required, since a die
-- with no stated size is not a die CR 706.1a can describe and a roll nothing
-- reads is an effect with no observable outcome.
--
-- CR 706.2's modifier is ELIDED when absent, as Draw's slot is: most rolls
-- print none, and a card that does write one (Diviner's Portent) carries the
-- Quantity the instruction adds. CR 706.1's `count` elides to one and `other`
-- to nothing, and `reading` to the choice, for the same reason: every roll but
-- the Endeavor cycle's and Neverwinter Hydra's throws one die and reads one
-- result. CR 706.1's `roller` elides to the controller and `extreme` to
-- nothing: only Chaos Dragon and Ricochet have every player roll, and only GO TO
-- JAIL names one player. CR 706.8a's `store` elides
-- to nothing: only Centaur of Attention stores its results. CR 706.6's `keep`
-- elides to nothing: only Berserker's Frenzy and Iron Mastiff ignore rolls of
-- their own.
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
