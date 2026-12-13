{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Seat where

import Control.Monad ((>=>))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.DraftNote as DraftNote
import qualified Parun.Codec.EventTeam as EventTeam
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
-- (CR 702.179b), the event team to none, and the graveyard order to Indifferent.
codec :: Codec.Codec Seat.Seat
codec = Fields.object $ do
  name <- Fields.required "name" Label.codec Seat.name
  life <- Fields.defaulted "life" 20 Common.integer Seat.life
  counters <- Fields.defaulted "counters" Map.empty (Common.multiset PlayerCounterKind.codec) Seat.counters
  team <- Fields.defaulted "team" Nothing (Common.maybe TeamId.codec) Seat.team
  range <- Fields.defaulted "range" Nothing (Common.maybe Common.natural) Seat.range
  emperor <- Fields.defaulted "emperor" False Common.boolean Seat.emperor
  speed <- Fields.defaulted "speed" Nothing (Common.maybe Common.natural) Seat.speed
  eventTeam <- Fields.defaulted "eventTeam" Nothing (Common.maybe EventTeam.codec) Seat.eventTeam
  graveyardOrder <- Fields.defaulted "graveyardOrder" GraveyardOrder.Type.Indifferent GraveyardOrder.codec Seat.graveyardOrder
  manaPool <- Fields.defaulted "manaPool" [] symbols Seat.manaPool
  battlefield <- Fields.defaulted "battlefield" Seq.empty (Common.seq Placement.codec) Seat.battlefield
  hand <- Fields.defaulted "hand" Seq.empty (Common.seq Placement.codec) Seat.hand
  graveyard <- Fields.defaulted "graveyard" Seq.empty (Common.seq Placement.codec) Seat.graveyard
  library <- Fields.defaulted "library" Seq.empty (Common.seq Placement.codec) Seat.library
  exile <- Fields.defaulted "exile" Seq.empty (Common.seq Placement.codec) Seat.exile
  command <- Fields.defaulted "command" Seq.empty (Common.seq Placement.codec) Seat.command
  ante <- Fields.defaulted "ante" Seq.empty (Common.seq Placement.codec) Seat.ante
  sideDecks <- Fields.defaulted "sideDecks" Map.empty (Common.keyedList (Common.keyValue SideDeck.codec (Common.seq Placement.codec))) Seat.sideDecks
  startingDeck <- Fields.defaulted "startingDeck" Map.empty (Common.multiset CardName.codec) Seat.startingDeck
  outsideTheGame <- Fields.defaulted "outsideTheGame" Map.empty (Common.multiset CardName.codec) Seat.outsideTheGame
  dungeons <- Fields.defaulted "dungeons" Set.empty (Common.set CardName.codec) Seat.dungeons
  stickerSheets <- Fields.defaulted "stickerSheets" Seq.empty (Common.seq Common.text) Seat.stickerSheets
  draftNotes <- Fields.defaulted "draftNotes" Map.empty (Common.keyedList (Common.keyValue CardName.codec (Common.seq DraftNote.codec))) Seat.draftNotes
  pure
    Seat.MkSeat
      { Seat.name = name,
        Seat.life = life,
        Seat.counters = counters,
        Seat.team = team,
        Seat.range = range,
        Seat.emperor = emperor,
        Seat.speed = speed,
        Seat.eventTeam = eventTeam,
        Seat.graveyardOrder = graveyardOrder,
        Seat.manaPool = manaPool,
        Seat.battlefield = battlefield,
        Seat.hand = hand,
        Seat.graveyard = graveyard,
        Seat.library = library,
        Seat.exile = exile,
        Seat.command = command,
        Seat.ante = ante,
        Seat.sideDecks = sideDecks,
        Seat.startingDeck = startingDeck,
        Seat.outsideTheGame = outsideTheGame,
        Seat.dungeons = dungeons,
        Seat.stickerSheets = stickerSheets,
        Seat.draftNotes = draftNotes
      }

-- | A pool as one letter per unit, CR 105.1's W, U, B, R and G and CR 106.1b's
-- C: @"RRC"@.
symbols :: Codec.Codec [ManaType.ManaType]
symbols =
  let letterOf manaType = case manaType of
        ManaType.Colored Color.White -> 'W'
        ManaType.Colored Color.Blue -> 'U'
        ManaType.Colored Color.Black -> 'B'
        ManaType.Colored Color.Red -> 'R'
        ManaType.Colored Color.Green -> 'G'
        ManaType.Colorless -> 'C'
      typeOf letter = case letter of
        'W' -> Right (ManaType.Colored Color.White)
        'U' -> Right (ManaType.Colored Color.Blue)
        'B' -> Right (ManaType.Colored Color.Black)
        'R' -> Right (ManaType.Colored Color.Red)
        'G' -> Right (ManaType.Colored Color.Green)
        'C' -> Right ManaType.Colorless
        _ -> Left (Text.pack ("not a mana symbol: " <> [letter]))
   in Common.scalar
        Schema.string
        (Codec.encode Common.text . Text.pack . fmap letterOf)
        (Codec.decode Common.text >=> (traverse typeOf . Text.unpack))
