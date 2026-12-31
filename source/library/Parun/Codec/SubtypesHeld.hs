{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypesHeld where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SubtypesHeld as SubtypesHeld

-- | Keyed by field, @mostCommon@ defaulting to False.
codec :: Codec.Codec SubtypesHeld.SubtypesHeld
codec =
  Fields.object $
    SubtypesHeld.MkSubtypesHeld
      <$> Fields.required "slot" SlotName.codec SubtypesHeld.slot
      <*> Fields.defaulted "mostCommon" False Common.boolean SubtypesHeld.mostCommon
