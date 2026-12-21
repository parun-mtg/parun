{-# LANGUAGE Safe #-}

module Parun.Codec.TurnMarker where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TurnMarker as TurnMarker

codec :: Codec.Codec TurnMarker.TurnMarker
codec =
  Fields.object $
    TurnMarker.MkTurnMarker
      <$> Fields.required "number" Common.natural TurnMarker.number
      <*> Fields.required "holder" PlayerId.codec TurnMarker.holder
      <*> Fields.required "underWay" Common.boolean TurnMarker.underWay
      <*> Fields.required "owesTurn" Common.boolean TurnMarker.owesTurn
      <*> Fields.required "removals" Common.natural TurnMarker.removals
      <*> Fields.defaulted "lapsed" False Common.boolean TurnMarker.lapsed
