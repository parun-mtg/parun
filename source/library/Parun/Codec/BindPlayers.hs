{-# LANGUAGE Safe #-}

module Parun.Codec.BindPlayers where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BindPlayers as BindPlayers

codec :: Codec.Codec BindPlayers.BindPlayers
codec =
  Fields.object $
    BindPlayers.MkBindPlayers
      <$> Fields.required "players" PlayerRef.codec BindPlayers.players
      <*> Fields.required "slot" SlotName.codec BindPlayers.slot
