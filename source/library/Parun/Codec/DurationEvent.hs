{-# LANGUAGE Safe #-}

module Parun.Codec.DurationEvent where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.Codec.RollTrigger as RollTrigger
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DurationEvent as DurationEvent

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
      Arm.payload "DieRolled" RollTrigger.codec DurationEvent.DieRolled (\x -> case x of DurationEvent.DieRolled y -> Just y; _ -> Nothing)
    ]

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
