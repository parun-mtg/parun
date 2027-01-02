{-# LANGUAGE Safe #-}

module Parun.Codec.PlaySubgame where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlaySubgame as PlaySubgame

codec :: Codec.Codec PlaySubgame.PlaySubgame
codec =
  Fields.object $
    PlaySubgame.MkPlaySubgame
      <$> Fields.required "winner" SlotName.codec PlaySubgame.winner
      <*> Fields.defaulted "startingLife" Nothing (Common.maybe Common.natural) PlaySubgame.startingLife
      <*> Fields.defaulted "onBattlefield" 0 Common.natural PlaySubgame.onBattlefield
