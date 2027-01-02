{-# LANGUAGE Safe #-}

module Parun.Codec.Seat where

import Control.Monad ((>=>))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.DraftNote as DraftNote
import qualified Parun.Codec.GraveyardOrder as GraveyardOrder
import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.Placement as Placement
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.SideDeck as SideDeck
import qualified Parun.Codec.TeamId as TeamId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.JsonSchema.Schema as Schema
import qualified Parun.Types.Color as Color
import qualified Parun.Types.GraveyardOrder as GraveyardOrder.Type
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Seat as Seat

-- | Life defaults to CR 119.1's twenty, the mana pool to empty, speed to none
-- (CR 702.179b), and the graveyard order to Indifferent.
codec :: Codec.Codec Seat.Seat
codec =
  Fields.object $
    Seat.MkSeat
      <$> Fields.required "name" Label.codec Seat.name
      <*> Fields.defaulted "life" 20 Common.integer Seat.life
      <*> Fields.defaulted "counters" Map.empty (Common.multiset PlayerCounterKind.codec) Seat.counters
      <*> Fields.defaulted "team" Nothing (Common.maybe TeamId.codec) Seat.team
      <*> Fields.defaulted "range" Nothing (Common.maybe Common.natural) Seat.range
      <*> Fields.defaulted "emperor" False Common.boolean Seat.emperor
      <*> Fields.defaulted "speed" Nothing (Common.maybe Common.natural) Seat.speed
      <*> Fields.defaulted "graveyardOrder" GraveyardOrder.Type.Indifferent GraveyardOrder.codec Seat.graveyardOrder
      <*> Fields.defaulted "manaPool" [] symbols Seat.manaPool
      <*> Fields.defaulted "battlefield" Seq.empty (Common.seq Placement.codec) Seat.battlefield
      <*> Fields.defaulted "hand" Seq.empty (Common.seq Placement.codec) Seat.hand
      <*> Fields.defaulted "graveyard" Seq.empty (Common.seq Placement.codec) Seat.graveyard
      <*> Fields.defaulted "library" Seq.empty (Common.seq Placement.codec) Seat.library
      <*> Fields.defaulted "exile" Seq.empty (Common.seq Placement.codec) Seat.exile
      <*> Fields.defaulted "command" Seq.empty (Common.seq Placement.codec) Seat.command
      <*> Fields.defaulted "ante" Seq.empty (Common.seq Placement.codec) Seat.ante
      <*> Fields.defaulted "sideDecks" Map.empty (Common.keyedList (Common.keyValue SideDeck.codec (Common.seq Placement.codec))) Seat.sideDecks
      <*> Fields.defaulted "startingDeck" Map.empty (Common.multiset CardName.codec) Seat.startingDeck
      <*> Fields.defaulted "outsideTheGame" Map.empty (Common.multiset CardName.codec) Seat.outsideTheGame
      <*> Fields.defaulted "dungeons" Set.empty (Common.set CardName.codec) Seat.dungeons
      <*> Fields.defaulted "stickerSheets" Seq.empty (Common.seq Common.text) Seat.stickerSheets
      <*> Fields.defaulted "draftNotes" Map.empty (Common.keyedList (Common.keyValue CardName.codec (Common.seq DraftNote.codec))) Seat.draftNotes
      <*> Fields.defaulted "gamesLost" 0 Common.natural Seat.gamesLost

-- | A pool as one letter per unit, CR 105.1's W, U, B, R and G and CR 106.1b's
-- C: @"RRC"@. Unprinted: gold mana's O and pink's K, which Parun.CardsSpec's check
-- keeps out of pools.
symbols :: Codec.Codec [ManaType.ManaType]
symbols =
  let letterOf manaType = case manaType of
        ManaType.Colored Color.White -> 'W'
        ManaType.Colored Color.Blue -> 'U'
        ManaType.Colored Color.Black -> 'B'
        ManaType.Colored Color.Red -> 'R'
        ManaType.Colored Color.Green -> 'G'
        ManaType.Colored Color.Gold -> 'O'
        ManaType.Colored Color.Pink -> 'K'
        ManaType.Colorless -> 'C'
      typeOf letter = case letter of
        'W' -> Right (ManaType.Colored Color.White)
        'U' -> Right (ManaType.Colored Color.Blue)
        'B' -> Right (ManaType.Colored Color.Black)
        'R' -> Right (ManaType.Colored Color.Red)
        'G' -> Right (ManaType.Colored Color.Green)
        'O' -> Right (ManaType.Colored Color.Gold)
        'K' -> Right (ManaType.Colored Color.Pink)
        'C' -> Right ManaType.Colorless
        _ -> Left (Text.pack ("not a mana symbol: " <> [letter]))
   in Common.scalar
        Schema.string
        (Codec.encode Common.text . Text.pack . fmap letterOf)
        (Codec.decode Common.text >=> (traverse typeOf . Text.unpack))
