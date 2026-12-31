{-# LANGUAGE Safe #-}

module Parun.Codec.AttackedBy where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackedBy as AttackedBy

codec :: Codec.Codec AttackedBy.AttackedBy
codec =
  Fields.object $
    AttackedBy.MkAttackedBy
      <$> Fields.required "slot" SlotName.codec AttackedBy.slot
      <*> Fields.defaulted "battles" False Common.boolean AttackedBy.battles
