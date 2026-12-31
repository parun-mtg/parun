{-# LANGUAGE Safe #-}

module Parun.Codec.DurationEvent where

import qualified Control.Monad as Monad
import qualified Data.Text as Text
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.Codec.RollTrigger as RollTrigger
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger.Type

codec :: Codec.Codec DurationEvent.DurationEvent
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "SourceTurnedFaceDown" DurationEvent.SourceTurnedFaceDown,
      Arm.payload "SpellCast" (Filter.codec Keyword.codec) DurationEvent.SpellCast (\x -> case x of DurationEvent.SpellCast y -> Just y; _ -> Nothing),
      Arm.payload "Planeswalked" PlaneswalkedFrom.codec DurationEvent.Planeswalked (\x -> case x of DurationEvent.Planeswalked y -> Just y; _ -> Nothing),
      Arm.nullary "SourceExiledCard" DurationEvent.SourceExiledCard,
      Arm.nullary "SourceLeftBattlefield" DurationEvent.SourceLeftBattlefield,
      Arm.payload "BoundCardCast" SlotName.codec DurationEvent.BoundCardCast (\x -> case x of DurationEvent.BoundCardCast y -> Just y; _ -> Nothing),
      Arm.payload "CardCast" ObjectId.codec DurationEvent.CardCast (\x -> case x of DurationEvent.CardCast y -> Just y; _ -> Nothing),
      Arm.payload "DieRolled" anyFinal DurationEvent.DieRolled (\x -> case x of DurationEvent.DieRolled y -> Just y; _ -> Nothing)
    ]

-- | A roll of any die, by its result: all Parun.Engine.Expiry's Rolled tells.
anyFinal :: Codec.Codec RollTrigger.Type.RollTrigger
anyFinal =
  let refusing watched =
        if RollTrigger.Type.roll watched == RollKind.AnyRoll && RollTrigger.Type.reading watched == RollReading.FinalResult
          then Right watched
          else Left (Text.pack "DieRolled: a roll to visit or a natural result is unprinted and not supported")
   in RollTrigger.codec {Codec.decode = Codec.decode RollTrigger.codec Monad.>=> refusing}

tagOf :: DurationEvent.DurationEvent -> String
tagOf x = case x of
  DurationEvent.SourceTurnedFaceDown {} -> "SourceTurnedFaceDown"
  DurationEvent.SpellCast {} -> "SpellCast"
  DurationEvent.Planeswalked {} -> "Planeswalked"
  DurationEvent.SourceExiledCard {} -> "SourceExiledCard"
  DurationEvent.SourceLeftBattlefield {} -> "SourceLeftBattlefield"
  DurationEvent.BoundCardCast {} -> "BoundCardCast"
  DurationEvent.CardCast {} -> "CardCast"
  DurationEvent.DieRolled {} -> "DieRolled"
