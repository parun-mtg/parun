{-# LANGUAGE Safe #-}

module Parun.Types.Player where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Companion as Companion
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StickerSheet as StickerSheet

data Player = MkPlayer
  { life :: Integer,
    -- | CR 103.4 / 119.1: the life total this player began the game with; on a team, the team's.
    startingLife :: Integer,
    status :: Status.Status,
    -- | CR 122.1: player counters, counted per kind; an absent kind is zero.
    counters :: Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural,
    -- | CR 701.54c: how many times the Ring has tempted this player.
    --
    -- Counted, since a tempted player may have no creature to designate
    -- (CR 701.54d). NOT a PlayerCounterKind: proliferate (CR 701.34a) would
    -- find it if it were.
    ringTemptations :: Natural.Natural,
    -- | CR 702.179b: this player's speed, or Nothing for a player who has none.
    --
    -- Not zero: CR 704.5aa starts a player's engines only when they have NO
    -- speed, though a card reads Nothing as zero (CR 702.179f).
    --
    -- NOT a PlayerCounterKind: proliferate (CR 701.34a) would find it if it
    -- were.
    --
    -- Not bounded above: CR 702.179d's 4 caps only its own climb, and an effect
    -- may pass it. Nothing lowers it unless a spell or ability says so
    -- (Hazoret, Godseeker's ruling, 2025-02-07).
    speed :: Maybe Natural.Natural,
    -- | Rainbow Dash: how cool this player is, as a percentage.
    --
    -- NOT a PlayerCounterKind: proliferate (CR 701.34a) would find it if it
    -- were.
    coolness :: Natural.Natural,
    -- | CR 702.131c \/ 702.195b: the rest-of-game marks this player has, which others may share.
    designations :: Set.Set PlayerDesignation.PlayerDesignation,
    -- | CR 903.3 / 702.124a: this player's commanders, designated by their deck or promoted since.
    --
    -- A card identity: CR 400.7 renews an ObjectId on every zone change, and a
    -- printing names every copy of the card.
    commander :: Set.Set CardIdentity.CardIdentity,
    -- | CR 903.8: how many times this player has CAST each commander from the command zone.
    --
    -- Absent key means zero. Keyed per commander (CR 702.124d;
    -- data/scenarios/commander/cr-702-124d-the-other-commander-ignores-this-one-s-casts.json)
    -- and by the card's identity, so another deck's copy of the same printing
    -- is a different commander.
    commanderCasts :: Map.Map CardIdentity.CardIdentity Natural.Natural,
    -- | CR 903.10a: how much COMBAT damage each commander has dealt this player this game.
    --
    -- Absent key means zero. Keyed by the card's identity, not an object
    -- (CR 400.7), its printing, which two decks may share, or its owner
    -- (CR 702.124d).
    commanderDamage :: Map.Map CardIdentity.CardIdentity Natural.Natural,
    -- | How much psychic damage this player has been dealt this game (The Countering Runner).
    psychicDamage :: Natural.Natural,
    -- | CR 309.2 / 309.2a: the dungeon cards this player owns from outside the game.
    --
    -- A supply: nothing is taken out when a dungeon enters the game, since
    -- CR 309.5b brings the SAME card back in as a new object.
    dungeons :: Set.Set PrintingId.PrintingId,
    -- | CR 400.11 / 400.11a: this player's own cards outside the game, counted per printing.
    --
    -- A stock, unlike `dungeons`: Parun.Engine.Event.Outside.bringIn spends an
    -- entry (CR 400.11b), and its giveOutside and putOutside add one.
    --
    -- NOT merged with `dungeons`: CR 309.2d forbids anything but venturing from
    -- bringing a dungeon card in, and Parun.Engine.Event.Outside.eligible would
    -- offer them.
    --
    -- Not here either: an outside-the-game copy (CR 707.13,
    -- GameState.outsideCopies), and a main game's cards as its subgame sees
    -- them (CR 730.4, GameState.outsideObjects).
    outsideTheGame :: Map.Map PrintingId.PrintingId Natural.Natural,
    -- | CR 108.3b: the copies given this player outside the game this game, less those they gave.
    --
    -- Counted in `outsideTheGame` already: Parun.Engine.Setup.funnelBack tells
    -- them from the cards a subgame brought in.
    givenOutside :: Map.Map PrintingId.PrintingId Integer,
    -- | CR 123.2 / 123.2c: the sticker sheets this player brought, revealed.
    --
    -- Kept on the player because CR 728.1 and CR 730.2 rerun CR 103.2d's draw
    -- with no Deck in hand.
    stickerSheets :: Seq.Seq StickerSheet.StickerSheet,
    -- | CR 103.2d: the positions in `stickerSheets` drawn for this game; only theirs are available.
    chosenStickerSheets :: Set.Set Natural.Natural,
    -- | CR 309.7: how many dungeons this player has completed, as their cards' owner (CR 309.6).
    --
    -- Beside the names below because completing one dungeon twice is two
    -- dungeons and one name (CR 309.5b). NOT a PlayerCounterKind: proliferate
    -- (CR 701.34a) would find it if it were.
    completedDungeons :: Natural.Natural,
    -- | CR 309.7: WHICH dungeons this player has completed, by name.
    --
    -- Names, since two printings of one dungeon are the same dungeon
    -- (CR 201.2a).
    completedDungeonNames :: Set.Set CardName.CardName,
    -- | CR 905.2b: what this player noted during the draft, by the name of the card noted for.
    draftNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | The lists this player keeps for this game, by the name its cards write each under.
    --
    -- Public, and begun again by a restart and a subgame (CR 728.1, 730.1b).
    gameNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | The rest of those lists, written in secret and revealed as the game ends (Syx, Robot Overlord).
    secretNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | CR 103.2a / 702.139b: this player's STARTING DECK, counted per printing.
    --
    -- Less the sideboard but with the commander; the vanguard and the dungeons
    -- were never in it (CR 309.2, 902.3). Empty for a game built without decks.
    --
    -- A snapshot, since a companion's condition (Parun.Engine.Companion) is
    -- asked after the opening hands have been drawn.
    startingDeck :: Map.Map PrintingId.PrintingId Natural.Natural,
    -- | CR 103.2a / 108.3: which cards those are, through every object each becomes (CR 400.7).
    --
    -- Apart from the count, since a conjured card shares its printing.
    startingCards :: Set.Set CardIdentity.CardIdentity,
    -- | CR 103.5 / 730.2: the cards this player began the subgame with on the battlefield (Tug of War).
    --
    -- Kept by a restart inside the subgame (CR 728.6), and read only as the
    -- subgame that wrote it ends.
    beganWith :: Set.Set CardIdentity.CardIdentity,
    -- | CR 905.1d: whether any of their card pool began this game outside library and command zone.
    --
    -- A snapshot: in their sideboard or exiled before the game, written as each
    -- game begins (Parun.Engine.Setup.notePools).
    leftCardsOut :: Bool,
    -- | CR 103.2b \/ 702.139a: the card this player revealed as their companion, and any an effect added.
    --
    -- NOT taken out of `outsideTheGame` when it is chosen: CR 116.2g, or its cast, spends it.
    companions :: Seq.Seq Companion.Companion,
    -- | CR 404.3: whether this player arranges the cards put into their graveyard together.
    graveyardOrder :: GraveyardOrder.GraveyardOrder,
    -- | The Unstable FAQ: the sprocket this player's CRANK! counter is on.
    --
    -- Not a PlayerCounterKind: proliferate (CR 701.34a) would find it if it
    -- were.
    crankCounter :: Designation.Designation
  }
  deriving (Eq, Ord, Show)
