{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerView where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Codec.AttackTarget as AttackTarget
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.EndedGame as EndedGame
import qualified Parun.Codec.LoggedEvent as LoggedEvent
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectView as ObjectView
import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Result as Result
import qualified Parun.Codec.SeatView as SeatView
import qualified Parun.Codec.Undoing as Undoing
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerView as PlayerView

-- | A bare object keyed by the record's field names: what a client is sent
-- in place of the game state.
codec :: Codec.Codec PlayerView.PlayerView
codec =
  Fields.object $
    PlayerView.MkPlayerView
      <$> Fields.required "viewer" (Common.maybe PlayerId.codec) PlayerView.viewer
      <*> Fields.required "game" Common.natural PlayerView.game
      <*> Fields.required "turn" Common.natural PlayerView.turn
      <*> Fields.defaulted "begun" True Common.boolean PlayerView.begun
      <*> Fields.required "phase" Phase.codec PlayerView.phase
      <*> Fields.defaulted "remaining" Seq.empty (Common.seq Phase.codec) PlayerView.remaining
      <*> Fields.defaulted "extra" False Common.boolean PlayerView.extra
      <*> Fields.required "active" PlayerId.codec PlayerView.active
      <*> Fields.required "priority" (Common.maybe PlayerId.codec) PlayerView.priority
      <*> Fields.required "seats" (Common.list SeatView.codec) PlayerView.seats
      <*> Fields.required "battlefield" (Common.list ObjectView.codec) PlayerView.battlefield
      <*> Fields.defaulted "phasedOut" [] (Common.list ObjectView.codec) PlayerView.phasedOut
      <*> Fields.defaulted "command" [] (Common.list ObjectView.codec) PlayerView.command
      <*> Fields.required "stack" (Common.list ObjectView.codec) PlayerView.stack
      <*> Fields.defaulted "attackers" Map.empty (Common.naturalMap ObjectId.codec AttackTarget.codec) PlayerView.attackers
      <*> Fields.defaulted "blockers" Map.empty (Common.naturalMap ObjectId.codec (Common.set ObjectId.codec)) PlayerView.blockers
      <*> Fields.defaulted "bands" [] (Common.list (Common.set ObjectId.codec)) PlayerView.bands
      <*> Fields.defaulted "parkedStacks" Map.empty (Common.naturalMap Common.natural (Common.list ObjectView.codec)) PlayerView.parkedStacks
      <*> Fields.required "witnessed" (Common.list LoggedEvent.codec) PlayerView.witnessed
      <*> Fields.required "witnessedLastTurn" (Common.list LoggedEvent.codec) PlayerView.witnessedLastTurn
      <*> Fields.defaulted "endedGames" Seq.empty (Common.seq EndedGame.codec) PlayerView.endedGames
      <*> Crown.holders PlayerId.codec PlayerView.crowns
      <*> Fields.defaulted "initiative" Nothing (Common.maybe PlayerId.codec) PlayerView.initiative
      <*> Fields.defaulted "daytime" Nothing (Common.maybe Daytime.codec) PlayerView.daytime
      <*> Fields.required "result" (Common.maybe Result.codec) PlayerView.result
      <*> Fields.required "undone" (Common.maybe Undoing.codec) PlayerView.undone
