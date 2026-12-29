{-# LANGUAGE Safe #-}

module Parun.Types.ConjureDestination where

import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.LibraryDepth as LibraryDepth

-- | Where an Alchemy conjure puts the card it creates.
--
-- Conjure is a DIGITAL-ONLY keyword action and is in no rule of the CR --
-- @data\/comprehensive-rules.txt@ does not contain the word -- so the authority
-- for this type is the printed sentence rather than a rule number: every card
-- that conjures says where the card goes, and this is that half of the
-- sentence.
--
-- Not a 'Parun.Types.Zone.Zone', for 'Parun.Types.SearchDestination''s reason:
-- most zones a Zone can name have no conjuring card behind them, and an
-- exhaustive case over the seven would be answering about zones no printing
-- reaches.
data ConjureDestination
  = -- | Emporium Thopterist\'s "conjure a card named Ornithopter into your
    -- hand".
    Hand
  | -- | Toralf\'s Disciple\'s "conjure four cards named Lightning Bolt into your
    -- library, then shuffle" names no place, so Nothing, and the card lands at
    -- 'Parun.Types.LibraryPosition.defaultValue' for the shuffle to move. Calim,
    -- Djinn Emperor\'s "seventh from the top" and Mine Security\'s "into the top
    -- eight cards of your library at random" state a depth, and "on top of your
    -- library" (Jewel Mine Overseer) is @FromTop 1@.
    Library (Maybe LibraryDepth.LibraryDepth)
  | -- | Shellfish Scholar\'s "conjure a card named Think Twice into your
    -- graveyard" (CR 404.1).
    Graveyard
  | -- | CR 403.1: Lam, Storm Crane Elder\'s "conjure a card named Monastery
    -- Mentor onto the battlefield". The only arm that is an ENTRY, wanting CR
    -- 616.1's loop and the CR 603.6a trigger scan, so
    -- Parun.Engine.Event.Create.conjureOntoBattlefield is a road of its own.
    --
    -- The 'Parun.Types.ConjureEntry.ConjureEntry' is the status (CR 110.5b),
    -- combat state (CR 508.4) and host (CR 303.4i) the sentence states. On the
    -- ARM because a card outside the battlefield has no status (CR 110.5d).
    Battlefield ConjureEntry.ConjureEntry
  | -- | Smog Smasher\'s "conjure a duplicate of target nontoken creature into
    -- exile" (CR 406.1).
    --
    -- A later clause names the card this arm exiled through
    -- 'Parun.Types.Conjure.slot' -- Dazzling Flameweaver\'s "you may play that
    -- card until the end of your next turn".
    Exile
  deriving (Eq, Ord, Show)
