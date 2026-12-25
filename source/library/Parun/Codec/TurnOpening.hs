{-# LANGUAGE Safe #-}

module Parun.Codec.TurnOpening where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.LastKnown as LastKnown
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TurnOpening as TurnOpening

codec :: Codec.Codec TurnOpening.TurnOpening
codec =
  Fields.object $
    TurnOpening.MkTurnOpening
      <$> Fields.defaulted "objects" Map.empty (Common.naturalMap ObjectId.codec LastKnown.codec) TurnOpening.objects
      <*> Fields.defaulted "lives" Map.empty (Common.naturalMap PlayerId.codec Common.integer) TurnOpening.lives
      <*> Crown.holders PlayerId.codec TurnOpening.crowns
      <*> Fields.defaulted "initiative" Nothing (Common.maybe PlayerId.codec) TurnOpening.initiative
