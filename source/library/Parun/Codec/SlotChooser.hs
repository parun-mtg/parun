{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.SlotChooser where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SlotChooser as SlotChooser

-- | A bare object keyed by the record's field names, the slot key omitted
-- where no Filter reads the seat, as for most choosers.
codec :: Codec.Codec SlotChooser.SlotChooser
codec = Fields.object $ do
  player <- Fields.required "player" PlayerRef.codec SlotChooser.player
  slot <- Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) SlotChooser.slot
  pure
    SlotChooser.MkSlotChooser
      { SlotChooser.player = player,
        SlotChooser.slot = slot
      }
