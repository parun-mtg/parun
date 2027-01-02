{-# LANGUAGE Safe #-}

module Parun.Codec.SeatView where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.DraftNote as DraftNote
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ObjectView as ObjectView
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerDesignation as PlayerDesignation
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.SideDeck as SideDeck
import qualified Parun.Codec.Status as Status
import qualified Parun.Codec.TeamId as TeamId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Status as Status.Type

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec SeatView.SeatView
codec =
  Fields.object $
    SeatView.MkSeatView
      <$> Fields.required "player" PlayerId.codec SeatView.player
      <*> Fields.defaulted "status" Status.Type.Playing Status.codec SeatView.status
      <*> Fields.defaulted "team" Nothing (Common.maybe TeamId.codec) SeatView.team
      <*> Fields.defaulted "archenemy" False Common.boolean SeatView.archenemy
      <*> Fields.required "life" Common.integer SeatView.life
      <*> Fields.required "counters" (Common.multiset PlayerCounterKind.codec) SeatView.counters
      <*> Fields.required "handSize" Common.natural SeatView.handSize
      <*> Fields.required "hand" (Common.list ObjectView.codec) SeatView.hand
      <*> Fields.defaulted "knownHand" [] (Common.list ObjectView.codec) SeatView.knownHand
      <*> Fields.required "librarySize" Common.natural SeatView.librarySize
      <*> Fields.required "library" (Common.list ObjectView.codec) SeatView.library
      <*> Fields.defaulted "libraryNames" [] (Common.list CardName.codec) SeatView.libraryNames
      <*> Fields.defaulted "sideDeckNames" Map.empty (Common.keyedList (Common.keyValue SideDeck.codec (Common.list CardName.codec))) SeatView.sideDeckNames
      <*> Fields.required "graveyard" (Common.list ObjectView.codec) SeatView.graveyard
      <*> Fields.required "exile" (Common.list ObjectView.codec) SeatView.exile
      <*> Fields.defaulted "ante" [] (Common.list ObjectView.codec) SeatView.ante
      <*> Fields.required "manaPool" Mana.codec SeatView.manaPool
      <*> Fields.defaulted "emptying" (Mana.Type.MkMana []) Mana.codec SeatView.emptying
      <*> Fields.defaulted "ringTemptations" 0 Common.natural SeatView.ringTemptations
      <*> Fields.defaulted "speed" Nothing (Common.maybe Common.natural) SeatView.speed
      <*> Fields.defaulted "coolness" 0 Common.natural SeatView.coolness
      <*> Fields.defaulted "designations" Set.empty (Common.set PlayerDesignation.codec) SeatView.designations
      <*> Fields.defaulted "completedDungeons" 0 Common.natural SeatView.completedDungeons
      <*> Fields.defaulted "draftNotes" Map.empty (Common.keyedList (Common.keyValue CardName.codec (Common.seq DraftNote.codec))) SeatView.draftNotes
      <*> Fields.defaulted "gameNotes" Map.empty (Common.keyedList (Common.keyValue CardName.codec (Common.seq DraftNote.codec))) SeatView.gameNotes
      <*> Fields.defaulted "commanderDamage" Map.empty (Common.naturalMap PlayerId.codec (Common.multiset CardName.codec)) SeatView.commanderDamage
      <*> Fields.defaulted "psychicDamage" 0 Common.natural SeatView.psychicDamage
