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
-- the things a player brings alongside it: CR 903.3's commander designation, CR
-- 902.3's vanguard card, CR 309.2's dungeon cards, CR 100.4's sideboard and CR
-- 315.2's conspiracies and the supplementary decks of Parun.Types.SideDeck.
--
-- The commander is NOT one of the `cards`: CR 903.6 starts it in the command
-- zone rather than the library, so counting it there would put a second copy in
-- the deck. SEVERAL and not one card, for CR 702.124a's partner abilities;
-- Parun.Engine.Commander.designations judges which pairs are legal.
data Deck = MkDeck
  { cards :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 903.3 \/ CR 702.124a: the cards designated as this deck's commanders,
    -- which CR 903.6 and CR 702.124b start in the command zone. Empty for every
    -- deck but a Commander deck's.
    --
    -- A multiset like `cards`: CR 903.13e lets a Commander Draft deck
    -- designate two of one card (The Prismatic Piper's ruling of 2020-11-10).
    commander :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 902.3: the vanguard card this player brings, which CR 313.2 keeps in
    -- the command zone for the whole game, so it is NOT one of the `cards`.
    -- ONE: CR 902.1 gives each player "one face-up vanguard card".
    vanguard :: Maybe Printing.Printing,
    -- | CR 309.2: the dungeon cards this player owns from OUTSIDE the game, not
    -- among `cards`. Setup records them on the player and mints no object;
    -- Parun.Engine.Dungeon.venture brings one into the game.
    --
    -- Any number: CR 309.3's limit of one is on the COMMAND ZONE
    -- (Parun.Engine.Dungeon.inDungeon). A Set, since two copies of one dungeon
    -- offer the same choice.
    dungeons :: Set.Set Printing.Printing,
    -- | CR 100.4 / 103.2a: the cards this player sets aside before the game,
    -- which CR 400.11a puts outside it, so these are not among `cards`.
    --
    -- A MULTISET, unlike `dungeons`: two copies of a card are two cards (CR
    -- 100.4a), and Parun.Engine.Event.Outside.bringIn spends them.
    -- Parun.Engine.Setup.createDeck interns these into Player.outsideTheGame,
    -- which is the pool the rules read.
    sideboard :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 315.2: the conspiracy cards this player puts from their sideboard into
    -- the command zone at the start of the game. The player's choice, arriving
    -- with the deck as the commander designation does; the conspiracies they
    -- leave behind stay in `sideboard`.
    --
    -- A multiset for `sideboard`'s reason: two copies of one conspiracy are two
    -- cards, and each functions (CR 315.5).
    conspiracies :: Map.Map Printing.Printing Natural.Natural,
    -- | CR 718.2 \/ 901.3 \/ 904.3 and the Unstable FAQ: the supplementary
    -- decks, which begin in the command zone rather than among `cards`. A
    -- multiset apiece: CR 718.2b lets a limited Attraction deck repeat a name,
    -- CR 904.3 two schemes of a name, and the FAQ a limited Contraption deck
    -- its duplicates. CR 901.3's one-of-each planar deck is Parun.Legality's to
    -- judge.
    sideDecks :: Map.Map SideDeck.SideDeck (Map.Map Printing.Printing Natural.Natural),
    -- | CR 123.2: the sticker sheets this player brings. A Seq, not a Set:
    -- CR 123.2b lets a limited player bring two of one sheet, and CR 123.3a
    -- keeps their stickers apart.
    stickerSheets :: Seq.Seq StickerSheet.StickerSheet,
    -- | CR 905.2b: what this player noted during a Conspiracy
    -- draft, by the name of the card they noted each for, in order
    -- (Player.draftNotes). Empty outside Conspiracy Draft.
    draftNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | CR 607.2n: the cards this player exiles before shuffling, by the name
    -- of the cards revealed to exile them (Arcane Savant). The player's
    -- choice, arriving with the deck as `conspiracies` does, and like them
    -- neither among `cards` nor left in `sideboard`. Parun.Legality judges
    -- it against the abilities of the cards named.
    exiledBeforeGame :: Map.Map CardName.CardName (Map.Map Printing.Printing Natural.Natural),
    -- | The event team this player is on (Player.eventTeam); Nothing for none.
    -- The player's and not the cards', arriving with the deck as `draftNotes`
    -- does (docs/decisions/where-a-players-event-team-comes-from.md).
    eventTeam :: Maybe EventTeam.EventTeam
  }
  deriving (Eq, Ord, Show)

-- | A deck with no commander, no vanguard, no dungeons, no sideboard, no
-- conspiracies, no supplementary decks, no draft notes, nothing exiled
-- before the game and no event team -- every format but Commander and Vanguard,
-- every game nobody ventures in, every game nobody wishes in, and every game
-- outside Conspiracy Draft.
fromCards :: Map.Map Printing.Printing Natural.Natural -> Deck
fromCards m = MkDeck {cards = m, commander = Map.empty, vanguard = Nothing, dungeons = Set.empty, sideboard = Map.empty, conspiracies = Map.empty, sideDecks = Map.empty, stickerSheets = Seq.empty, draftNotes = Map.empty, exiledBeforeGame = Map.empty, eventTeam = Nothing}
