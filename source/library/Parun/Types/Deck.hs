{-# LANGUAGE Safe #-}

module Parun.Types.Deck where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.EventTeam as EventTeam
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.StickerSheet as StickerSheet

-- | A deck: the multiset of printings a player's library is built from, plus
-- the things a player brings alongside it.
--
-- The commander is NOT one of the `cards`: CR 903.6 starts it in the command
-- zone rather than the library, so counting it there would put a second copy in
-- the deck.
data Deck = MkDeck
  { cards :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 903.3 \/ CR 702.124a: the cards designated as this deck's commanders.
    --
    -- A multiset: CR 903.13e lets a Commander Draft deck designate two of one
    -- card.
    commander :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 902.3: the vanguard card, in the command zone for the whole game (CR 313.2).
    vanguard :: Maybe Printing.Printing,
    -- | CR 309.2: the dungeon cards this player owns from OUTSIDE the game, any number.
    dungeons :: Set.Set Printing.Printing,
    -- | CR 100.4 / 103.2a: the cards this player sets aside, outside the game (CR 400.11a).
    sideboard :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 315.2: the conspiracy cards moved from the sideboard into the command zone at the start.
    conspiracies :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 718.2 \/ 901.3 \/ 904.3: the supplementary decks, which begin in the command zone.
    sideDecks :: Map.Map SideDeck.SideDeck (Map.Map Printing.Printing Natural.Natural),
    -- | CR 123.2: the sticker sheets this player brings, equal ones kept apart (CR 123.3a).
    stickerSheets :: Seq.Seq StickerSheet.StickerSheet,
    -- | CR 905.2b: what this player noted during a Conspiracy draft, by card name, in order.
    draftNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | CR 607.2n: the cards exiled before shuffling, by the name of the cards revealed to do so.
    --
    -- Neither among `cards` nor left in `sideboard`.
    exiledBeforeGame :: Map.Map CardName.CardName (Map.Map Printing.Printing Natural.Natural),
    -- | The event team this player is on (Player.eventTeam); Nothing for none.
    --
    -- (docs/decisions/where-a-players-event-team-comes-from.md)
    eventTeam :: Maybe EventTeam.EventTeam
  }
  deriving (Eq, Ord, Show)

-- | A deck of these cards and nothing alongside them.
fromCards :: Map.Map Printing.Printing Natural.Natural -> Deck
fromCards m = MkDeck {cards = m, commander = Map.empty, vanguard = Nothing, dungeons = Set.empty, sideboard = Map.empty, conspiracies = Map.empty, sideDecks = Map.empty, stickerSheets = Seq.empty, draftNotes = Map.empty, exiledBeforeGame = Map.empty, eventTeam = Nothing}
