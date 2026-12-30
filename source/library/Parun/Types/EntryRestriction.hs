{-# LANGUAGE Safe #-}

module Parun.Types.EntryRestriction where

import qualified Data.Set as Set
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Zone as Zone

-- | CR 101.2 / CR 400.4a: one printed ENTRY PROHIBITION -- an effect saying an
-- object "can't enter the battlefield" (Grafdigger's Cage, Worms of the Earth).
-- The object remains in its previous zone (CR 400.4a, 701.40f).
--
-- Not a Parun.Types.Modification, for Parun.Types.ObjectRestriction's reason
-- (CR 613.11, 101.2a).
--
-- Not a Parun.Types.ReplacementEffect (CR 614.17): a redirect is a zone change,
-- so CR 400.7 would mint a new object, where a refusal leaves the SAME object
-- in its zone. data/scenarios/entry-restriction's "CR 101.2 no creature card in
-- a graveyard can enter the battlefield" separates the two.
--
-- Gathered LIVE from the battlefield on every entry and never captured, so CR
-- 611.3a lets it reach cards that were not in a graveyard when it began.
--
-- Parun.Engine.EntryRestriction is the only rules module that may
-- interpret it.
data EntryRestriction = MkEntryRestriction
  { -- | Which objects can't enter the battlefield. An Affected, not a bare
    -- ObjectId, so the set is re-derived on every entry -- the field name every
    -- sibling restriction spells, and for its reason: it names the RESTRICTED
    -- objects, never something they act on.
    affected :: Affected.Affected,
    -- | Which zones the object must be LEAVING for the prohibition to reach it,
    -- read as the zone it is in when the move is judged (CR 400.4a).
    -- Grafdigger's Cage names the graveyard and the library; Worms of the
    -- Earth's "lands can't enter the battlefield" names none, which is the full
    -- set.
    --
    -- Whether the set holds Zone.Battlefield also decides whether a restriction
    -- reaches CR 111.5's token, since Parun.Engine.Event.Create.createTokens
    -- asks about a token already minted onto the battlefield.
    --
    -- A FIELD rather than an atom of the affected filter:
    -- @Affected.MatchingOffBattlefield@ alone reaches THE STACK too, where a
    -- hardcast creature spell sits on its way to becoming a permanent.
    -- data/scenarios/entry-restriction's "CR 101.2 a hardcast creature spell is
    -- not in a graveyard or a library, so it still enters" proves the Cage
    -- spares it. Filter.IsInZone asks where a candidate IS, and this asks where
    -- a MOVE is FROM.
    origins :: Set.Set Zone.Zone
  }
  deriving (Eq, Ord, Show)
