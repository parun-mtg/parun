{-# LANGUAGE Safe #-}

module Parun.Types.EntryRestriction where

import qualified Data.Set as Set
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Zone as Zone

-- | CR 101.2 / CR 400.4a: one printed entry prohibition, an effect saying an
-- object "can't enter the battlefield". The object remains in its previous
-- zone.
--
-- Not a Parun.Types.ReplacementEffect (CR 614.17): a redirect is a zone change,
-- so CR 400.7 would mint a new object, where a refusal leaves the same one in
-- its zone
-- (data/scenarios/entry-restriction/cr-101-2-no-creature-card-in-a-graveyard-can-enter-the-battlefield.json).
--
-- Gathered live from the battlefield on every entry and never captured
-- (CR 611.3a).
data EntryRestriction = MkEntryRestriction
  { -- | Which objects can't enter the battlefield, re-derived on every entry.
    affected :: Affected.Affected,
    -- | Which zones the object must be leaving (CR 400.4a); every zone where none is printed.
    --
    -- Holding Zone.Battlefield makes it reach CR 111.5's token, asked about
    -- once it is minted there.
    --
    -- The affected filter alone would reach the stack too, where a hardcast
    -- creature spell sits
    -- (data/scenarios/entry-restriction/cr-101-2-a-hardcast-creature-spell-is-not-in-a-graveyard-or-a-library-so-it-stil.json).
    origins :: Set.Set Zone.Zone
  }
  deriving (Eq, Ord, Show)
