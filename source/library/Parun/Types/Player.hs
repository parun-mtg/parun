{-# LANGUAGE Safe #-}

module Parun.Types.Player where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.EventTeam as EventTeam
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StickerSheet as StickerSheet

data Player = MkPlayer
  { life :: Integer,
    -- | CR 103.4 / 119.1: the life total this player began the game with, fixed
    -- at setup. A shared team total's member holds the team's (CR 119.1a, 810.4,
    -- CR 810.9a's reading of an individual's total); a restart (CR 728.1) and a
    -- subgame (CR 730.2) set it afresh under rule 103.
    startingLife :: Integer,
    status :: Status.Status,
    -- | CR 122.1: player counters, counted per kind. Unlike object counters (CR
    -- 122.2, which cease to exist on a zone change), these persist for the whole
    -- game -- a player never changes zones. Absent kind means zero
    -- (Map.findWithDefault 0), the convention Object.counters uses.
    counters :: Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural,
    -- | CR 701.54c: how many times the Ring has tempted this player. Never
    -- falls.
    --
    -- Counted rather than derived: a player with no creatures is tempted and
    -- designates nothing (CR 701.54d), so neither the Ring-bearer nor the
    -- emblem can stand in for this. NOT a PlayerCounterKind: rule 701.54 calls
    -- it no counter, and proliferate (CR 701.34a) would find it if it were.
    ringTemptations :: Natural.Natural,
    -- | CR 702.179b: this player's speed, or Nothing for a player who has none.
    -- A THIRD state and not a zero: CR 704.5aa starts a player's engines only
    -- when they have NO speed. A card reads Nothing as zero (CR 702.179f,
    -- Parun.Engine.Quantity).
    --
    -- NOT a PlayerCounterKind: rule 702.179 calls speed no counter, and
    -- proliferate (CR 701.34a) would find it if it were.
    --
    -- Not bounded above: CR 702.179d's 4 caps only its own climb, and an effect
    -- may pass it. Nothing lowers it unless a spell or ability says so
    -- (Hazoret, Godseeker's ruling of 2025-02-07).
    speed :: Maybe Natural.Natural,
    -- | CR 702.131c \/ 702.195b: the rest-of-game marks this player has, empty
    -- for a player with none. A SET per player rather than a seat per mark on
    -- GameState, since any number of players may have one at the same time.
    designations :: Set.Set PlayerDesignation.PlayerDesignation,
    -- | The event team the player is on, fixed before the game and never
    -- written in it; Nothing for a player on none
    -- (docs/decisions/where-a-players-event-team-comes-from.md).
    eventTeam :: Maybe EventTeam.EventTeam,
    -- | CR 903.3: the cards this player designated as their commanders, empty
    -- outside a Commander game; fixed before the game begins. A SET, because
    -- CR 702.124a's partner abilities designate two.
    --
    -- A CARD IDENTITY and not an ObjectId, which CR 400.7 renews on every zone
    -- change, nor a printing, which names every copy of the card. The starting
    -- owner in Object.identity is the player whose deck designated it.
    commander :: Set.Set CardIdentity.CardIdentity,
    -- | CR 903.8: how many times this player has cast each of their commanders
    -- from the command zone this game (Parun.Engine.Cost.commanderTax).
    -- Absent key means zero. Counts CASTS and not returns.
    --
    -- Keyed PER COMMANDER (CR 702.124d), as
    -- data/scenarios/commander/cr-702-124d-the-other-commander-ignores-this-one-s-casts.json
    -- proves, and by the card's identity, so another deck's copy of the same
    -- printing that this player has come to own is a different commander.
    commanderCasts :: Map.Map CardIdentity.CardIdentity Natural.Natural,
    -- | CR 903.10a: how much COMBAT damage this player has been dealt by each
    -- commander, over the course of the game. Absent key means zero; only
    -- ever climbs. Keyed by the COMMANDER's card identity, not an object (CR
    -- 400.7), its printing, which two decks may share, or its owner (CR
    -- 702.124d).
    commanderDamage :: Map.Map CardIdentity.CardIdentity Natural.Natural,
    -- | CR 309.2 / 309.2a: the dungeon cards this player owns from outside the
    -- game, copied from Deck.dungeons by Parun.Engine.Setup.createDeck;
    -- Prompt.ChooseDungeon offers them.
    --
    -- PRINTINGS and not ObjectIds: there is no object until CR 701.49a brings a
    -- card into the command zone, and CR 309.5b brings the SAME card back in as
    -- a new one. Nothing is taken out when a dungeon enters the game, so this
    -- is a supply rather than a stock.
    dungeons :: Set.Set PrintingId.PrintingId,
    -- | CR 400.11 / 400.11a: the cards this player owns that are outside the
    -- game, counted per printing. Empty for a player who brought no sideboard.
    --
    -- Every rule that reaches in asks for the acting player's OWN cards (CR
    -- 108.3b, 701.23j), so ownership is the key. PrintingIds and no object:
    -- outside the game is not a zone (CR 400.11).
    --
    -- COUNTED, unlike `dungeons`: this is a STOCK.
    -- Parun.Engine.Event.Outside.bringIn spends an entry, a card brought into
    -- the game being in it (CR 400.11b).
    --
    -- NOT merged with `dungeons`: CR 309.2d forbids anything but venturing from
    -- bringing a dungeon card in, and Parun.Engine.Event.Outside.eligible would
    -- offer them to Burning Wish.
    --
    -- Not here either: an outside-the-game copy (CR 707.13,
    -- GameState.outsideCopies), and a main game's cards as its subgame sees
    -- them (CR 730.4, GameState.outsideObjects).
    outsideTheGame :: Map.Map PrintingId.PrintingId Natural.Natural,
    -- | CR 123.2 / 123.2c: the sticker sheets this player brought, revealed.
    -- Kept on the player for `dungeons`' reason: CR 728.1 and CR 730.2 rerun
    -- CR 103.2d's draw with no Deck in hand.
    stickerSheets :: Seq.Seq StickerSheet.StickerSheet,
    -- | CR 103.2d: the positions in `stickerSheets` drawn for this game. Only
    -- their stickers are available (Parun.Engine.StickerSupply.available).
    chosenStickerSheets :: Set.Set Natural.Natural,
    -- | CR 309.7: how many dungeons this player has completed, keyed on the
    -- dungeon card's OWNER (CR 309.6). Parun.Engine.Dungeon.remove is the sole
    -- writer, for CR 701.49c and CR 704.5t alike.
    --
    -- A COUNT beside the names below: a player who completed Undercity twice
    -- has completed two dungeons and one name (CR 309.5b). NOT a
    -- PlayerCounterKind: rule 309 calls it no counter, and proliferate (CR
    -- 701.34a) would find it if it were.
    completedDungeons :: Natural.Natural,
    -- | CR 309.7: WHICH dungeons this player has completed, by name (Acererak
    -- the Archlich). NAMES and not PrintingIds: two printings of one dungeon
    -- are the same dungeon (CR 201.2a).
    completedDungeonNames :: Set.Set CardName.CardName,
    -- | CR 905.2b: what this player noted during the draft, by the name of the
    -- card they noted each for (Lurking Automaton's number, Regicide's
    -- colours). Copied from Deck.draftNotes by Parun.Engine.Setup.createDeck
    -- and never written after (CR 905.1d).
    draftNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | CR 103.2a / 702.139b: this player's STARTING DECK, counted per printing
    -- -- their deck once the sideboard has been set aside, and before the
    -- commander is, so Deck.cards plus Deck.commander. Empty for a game built
    -- without decks. Neither the vanguard nor the dungeons were ever in it (CR
    -- 309.2, 902.3).
    --
    -- A SNAPSHOT and not a live read of the library: a companion's condition
    -- (Parun.Engine.Companion) is asked after the opening hands have been
    -- drawn. Written once per game, by Parun.Engine.Setup.createDeck and, for
    -- CR 728.1's restart and CR 730.2's subgame,
    -- Parun.Engine.Setup.startGameFromCards.
    startingDeck :: Map.Map PrintingId.PrintingId Natural.Natural,
    -- | CR 905.1d: whether a card of this player's card pool started this game
    -- outside their library and the command zone: in their sideboard or exiled
    -- before the game. A SNAPSHOT for `startingDeck`'s reason, written as each
    -- game begins (Parun.Engine.Setup.notePools).
    leftCardsOut :: Bool,
    -- | CR 103.2b \/ 702.139a: the card this player revealed from outside the
    -- game as their companion, if any; at most ONE. An OutsideCard and not an
    -- ObjectId, since CR 400.11 gives it no object until CR 116.2g brings it
    -- in.
    --
    -- NOT taken out of Player.outsideTheGame when it is chosen: CR 116.2g is
    -- what spends it.
    companion :: Maybe OutsideCard.OutsideCard,
    -- | CR 116.2g: has this player already taken the companion special action
    -- this game? Parun.Engine.Companion.take is its sole writer. Separate
    -- from `companion` rather than clearing it, because a card that reads
    -- "your chosen companion" would still find it.
    companionTaken :: Bool,
    -- | CR 404.3: whether this player arranges the cards put into their
    -- graveyard together, their own standing setting (Parun.Types.GraveyardOrder).
    graveyardOrder :: GraveyardOrder.GraveyardOrder,
    -- | The Unstable FAQ: the sprocket this player's CRANK! counter is on,
    -- which starts the game on the third and moves on at the beginning of each
    -- of their upkeeps in which they control a Contraption
    -- (Parun.Engine.Contraption.crank). Not a PlayerCounterKind, for `speed`'s
    -- reason: a marker no effect adds or removes, which proliferate (CR
    -- 701.34a) would find if it were one.
    crankCounter :: Designation.Designation
  }
  deriving (Eq, Ord, Show)
