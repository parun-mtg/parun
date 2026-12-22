{-# LANGUAGE Safe #-}

module Parun.Codec.Board where

import qualified Data.Sequence as Seq
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.Seat as Seat
import qualified Parun.Codec.StackPlacement as StackPlacement
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Board as Board

codec :: Codec.Codec Board.Board
codec =
  Fields.object $
    Board.MkBoard
      <$> Fields.required "seats" (Common.nonEmpty Seat.codec) Board.seats
      <*> Fields.required "active" Label.codec Board.active
      <*> Fields.defaulted "stack" Seq.empty (Common.seq StackPlacement.codec) Board.stack
      <*> Fields.defaulted "turn" 1 Common.natural Board.turn
      <*> Fields.required "step" Phase.flat Board.phase
      <*> Crown.holders Label.codec Board.crowns
      <*> Fields.defaulted "initiative" Nothing (Common.maybe Label.codec) Board.initiative
      <*> Fields.defaulted "attackOption" (Just AttackOption.MultiplePlayers) (Common.maybe Arm.enum) Board.attackOption
      <*> Fields.defaulted "brawl" False Common.boolean Board.brawl
      <*> Fields.defaulted "sharedTeamTurns" False Common.boolean Board.sharedTeamTurns
      <*> Fields.defaulted "sharedTeamLife" False Common.boolean Board.sharedTeamLife
      <*> Fields.defaulted "deployCreatures" False Common.boolean Board.deployCreatures
      <*> Fields.defaulted "twoHeadedGiant" False Common.boolean Board.twoHeadedGiant
      <*> Fields.defaulted "alternatingTeams" False Common.boolean Board.alternatingTeams
      <*> Fields.defaulted "ante" False Common.boolean Board.ante
