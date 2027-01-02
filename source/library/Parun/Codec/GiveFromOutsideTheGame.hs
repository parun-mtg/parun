{-# LANGUAGE Safe #-}

module Parun.Codec.GiveFromOutsideTheGame where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec GiveFromOutsideTheGame.GiveFromOutsideTheGame
codec =
  Fields.object $
    GiveFromOutsideTheGame.MkGiveFromOutsideTheGame
      <$> Fields.required "filter" (Filter.codec Keyword.codec) GiveFromOutsideTheGame.filter
      <*> Fields.required "player" SlotName.codec GiveFromOutsideTheGame.player
      <*> Fields.required "slot" SlotName.codec GiveFromOutsideTheGame.slot
