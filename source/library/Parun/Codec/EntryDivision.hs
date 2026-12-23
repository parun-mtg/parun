{-# LANGUAGE Safe #-}

module Parun.Codec.EntryDivision where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryDivision as EntryDivision

codec :: Codec.Codec EntryDivision.EntryDivision
codec =
  Fields.object $
    EntryDivision.MkEntryDivision
      <$> Fields.required "putter" PlayerRef.codec EntryDivision.putter
      <*> Fields.required "slot" SlotName.codec EntryDivision.slot
      <*> Fields.required "under" PlayerRef.codec EntryDivision.under
