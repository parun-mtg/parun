{-# LANGUAGE Safe #-}

module Parun.Types.Scope where

import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.ZonePosition as ZonePosition

-- | What a Parun.Types.Count folds over: a zone's current residents, the event
-- log, the players themselves, the objects one of the surrounding
-- announcement's slots names, one POSITION in a zone, a zone as the
-- turn began, or every zone at once. Seven domains rather than one because the second reads CR 608.2h
-- last-known information from a stored snapshot, not a live object, the third
-- folds over candidates CR 109.1 says are not objects at all, the fourth takes
-- its candidates from the resolution's bindings rather than from the board, the
-- fifth narrows the first's candidates before the Filter is asked rather than
-- after, the sixth reads a board CR 502.1 and 502.3 have since changed, and
-- the seventh's candidates span zones no one InZone names together.
--
-- A MANA POOL is deliberately not an arm of its own: the pool is none of CR 400.1's
-- zones (CR 106.4 attaches it to a player instead), and a Count's Filter and
-- Aggregation have nothing to say about a mana unit. Parun.Types.ManaCount is the
-- parallel axis, and its haddock carries the argument in full.
data Scope keyword
  = InZone InZone.InZone
  | -- | CR 608.2i: effects that look back in time.
    InHistory (EventShape.EventShape keyword)
  | -- | CR 102.1: the PLAYERS the reference names -- Tyranid Invasion's "the
    -- number of opponents you have". The candidates are not objects (CR 109.1),
    -- so each is seen through Parun.Engine.Count.playerView.
    --
    -- Parun.Engine.Count.playersFor answers the PlayerRef, and folds through
    -- Game.stillPlaying, so CR 800.4a's departed seat is not counted;
    -- PlayerRef.LostTheGame names departed seats, so
    -- Parun.Engine.Count.historyPlayersFor answers it.
    --
    -- The Filter runs over the players. Filter.IsPlayer, DealtDamageThisTurn,
    -- LostLifeThisTurn and DeclaredThisTurn are answered off the view;
    -- Controls, IsControllerOfBound, CardsInZone, HasLife and HoldsBoundAtLeast
    -- are BAKED against the board at Parun.Engine.Count.bakePerspective, asking
    -- what no view of a player could carry. Say "opponents" through the
    -- REFERENCE, not through a filter atom.
    OverPlayers PlayerRef.PlayerRef
  | -- | CR 400.7j: the objects the named slot of the surrounding announcement
    -- is bound to, wherever they wound up -- Psychic Miasma's "if a land card
    -- is discarded this way". Read from the resolution's bindings rather than a
    -- zone, which is what lets it follow a CR 614 redirect.
    --
    -- An ARRIVAL counts in a PUBLIC destination, or REVEALED in a hidden zone
    -- (CR 701.9c; Parun.Engine.Count.findableAfterMove), asked of where it
    -- landed even once it has moved again. An unrevealed one still counts
    -- toward a tally asking nothing of characteristics
    -- (Parun.Engine.Count.countsWithoutCharacteristics).
    --
    -- A target slot bound before this resolution moved it (Hour of Glory's "if
    -- that creature was a God"), or a group of departures, names a DEPARTURE:
    -- its CR 608.2h last known information is read wherever it went.
    -- BoundReading.BeforeMove reads each arrival as that departure, once per
    -- permanent (Flood of Tears; CR 713.8e).
    OverBound BoundReading.BoundReading SlotName.SlotName
  | -- | CR 401.2 / 404.1: the cards at this position of each library or graveyard
    -- the InZone names; no candidate in an unordered zone.
    InPosition ZonePosition.ZonePosition InZone.InZone
  | -- | CR 500.12: the InZone's residents as this turn began, seen through
    -- TurnOpening.objects, which records the battlefield and the hands.
    AsTurnBegan InZone.InZone
  | -- | CR 400.1: the objects in every zone; the Filter says which -- Tangleweave
    -- Armor's "your commanders", found in all zones (CR 903.3e).
    Anywhere
  deriving (Eq, Ord, Show)
