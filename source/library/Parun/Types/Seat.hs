{-# LANGUAGE Safe #-}

module Parun.Types.Seat where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.EventTeam as EventTeam
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TeamId as TeamId

-- | One player on a scenario's board. Each zone lists its cards in creation
-- order, which is what numbers a card-name reference.
data Seat = MkSeat
  { name :: Label.Label,
    life :: Integer,
    -- | CR 122.1: the player's counters, by kind.
    counters :: Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural,
    -- | CR 808.1: the player's team, if the game is played between teams.
    team :: Maybe TeamId.TeamId,
    -- | CR 801.2a: the player's range of influence; Nothing is unlimited.
    range :: Maybe Natural.Natural,
    -- | CR 809.2: whether the player is their team's emperor.
    emperor :: Bool,
    -- | CR 702.179b: the player's speed; Nothing for a player who has none.
    speed :: Maybe Natural.Natural,
    -- | The player's event team (Player.eventTeam); Nothing for none.
    eventTeam :: Maybe EventTeam.EventTeam,
    -- | CR 404.3: whether the player arranges cards put into their graveyard
    -- at the same time.
    graveyardOrder :: GraveyardOrder.GraveyardOrder,
    -- | CR 106.4: the unrestricted mana already in the player's pool, one type
    -- per unit.
    manaPool :: [ManaType.ManaType],
    battlefield :: Seq.Seq Placement.Placement,
    hand :: Seq.Seq Placement.Placement,
    graveyard :: Seq.Seq Placement.Placement,
    -- | Top card first (CR 401.2, CR 121.1).
    library :: Seq.Seq Placement.Placement,
    -- | Face up (CR 406.3), owned by this seat.
    exile :: Seq.Seq Placement.Placement,
    -- | CR 408.1: the command zone, owned by this seat.
    command :: Seq.Seq Placement.Placement,
    -- | CR 407: the ante zone, owned by this seat.
    ante :: Seq.Seq Placement.Placement,
    -- | CR 718.2 / 904.3: the supplementary decks this seat brings, each top
    -- first and face down in the command zone.
    sideDecks :: Map.Map SideDeck.SideDeck (Seq.Seq Placement.Placement),
    -- | CR 103.2a: the player's starting deck, counted by name, which no zone
    -- above records once the game has begun.
    startingDeck :: Map.Map CardName.CardName Natural.Natural,
    -- | CR 400.11a: the cards the player has outside the game, counted by
    -- name, which no zone above records.
    outsideTheGame :: Map.Map CardName.CardName Natural.Natural,
    -- | CR 309.2: the dungeon cards the player owns outside the game, by name
    -- (Player.dungeons).
    dungeons :: Set.Set CardName.CardName,
    -- | CR 123.2: the sticker sheets the player brought, by name, every one
    -- chosen (Player.stickerSheets, Player.chosenStickerSheets).
    stickerSheets :: Seq.Seq Text.Text,
    -- | CR 905.2b: what the player noted during the draft, by card
    -- name (Player.draftNotes).
    draftNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote)
  }
  deriving (Eq, Ord, Show)
