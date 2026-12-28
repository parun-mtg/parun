{-# LANGUAGE Safe #-}

module Parun.Types.EntryRestriction where

import qualified Data.Set as Set
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Zone as Zone

-- | CR 101.2 / CR 400.4a: one printed ENTRY PROHIBITION -- an effect saying an
-- object "can't enter the battlefield". Grafdigger's Cage's first sentence
-- ("creature cards in graveyards and libraries can't enter the battlefield") is
-- one of the pool's printings; Worms of the Earth's "lands can't enter the
-- battlefield" is the other kind, naming no zone.
--
-- The two rules divide the sentence. CR 101.2 gives the "can't" its force over
-- whatever allowed or directed the entry. CR 400.4a says what happens instead --
-- "it remains in its previous zone" -- which it states for a CARD TYPE that can't
-- enter rather than for an effect, and which CR 701.40f states again for a
-- prohibited manifest; both readings of "an object that can't enter" get the same
-- answer, which is why this type answers only a Bool.
--
-- Not a Parun.Types.Modification, for Parun.Types.ObjectRestriction's reason (CR
-- 613.11, 101.2a).
--
-- Not a Parun.Types.ReplacementEffect (CR 614.17): a redirect is a zone change,
-- so CR 400.7 would mint a new object, where a refusal leaves the SAME object in
-- its zone. data/scenarios/entry-restriction's "CR 101.2 no creature card in a
-- graveyard can enter the battlefield" separates the two.
--
-- NOT a Parun.Types.PlayerEffect either: every arm of that type is scoped to a
-- PLAYER, and "creature cards in graveyards can't enter the battlefield" is
-- scoped to an OBJECT that need not be the prohibition's controller's.
--
-- Gathered LIVE from the battlefield on every entry and never captured, the
-- posture every sibling carrier takes: a Grafdigger's Cage that left the
-- battlefield lifts its prohibition with nothing to unwind, and CR 611.3a lets it
-- reach cards that were not in a graveyard when it began.
--
-- Open-half card data, classified rather than identified:
-- Parun.Engine.EntryRestriction is the only module that may read it, and it
-- answers a Bool about one object's move.
data EntryRestriction = MkEntryRestriction
  { -- | Which objects can't enter the battlefield. An Affected, not a bare
    -- ObjectId, so the set is re-derived on every entry -- the field name every
    -- sibling restriction spells, and for its reason: it names the RESTRICTED
    -- objects, never something they act on.
    affected :: Affected.Affected,
    -- | Which zones the object must be LEAVING for the prohibition to reach it.
    -- Grafdigger's Cage names the graveyard and the library; Worms of the Earth's
    -- "lands can't enter the battlefield" names none, i.e. every zone, which is
    -- the full set.
    --
    -- Whether the set holds Zone.Battlefield is also what decides whether a
    -- restriction reaches CR 111.5's token, since Parun.Engine.Event.Create.createTokens
    -- asks about a token already minted onto the battlefield: a restriction that
    -- names zones names off-battlefield ones, and only a zone-unscoped one carries
    -- the full set.
    --
    -- A FIELD rather than an atom of the affected filter above, and this is the
    -- difference between the card and a bug: @Affected.MatchingOffBattlefield@
    -- alone reaches every zone but the battlefield -- INCLUDING THE STACK, where
    -- an ordinary hardcast creature spell sits on its way to becoming a
    -- permanent. Grafdigger's Cage does not touch that spell, and
    -- Parun.EntryRestrictionSpec's "a hardcast creature spell still enters" is the
    -- control leg that proves it.
    --
    -- Not Filter.IsInZone in the filter either, though that atom exists: it asks
    -- where a candidate IS, and this asks where a MOVE is FROM. The two coincide
    -- only while the object has not yet been re-homed, and CR 400.4a's "remains in
    -- its previous zone" is a sentence about the move.
    --
    -- A Set rather than a Maybe: the pool's printings name two zones and none,
    -- and Parun.Types.Zone is a small closed enum, so the empty-set case never has
    -- to mean "all".
    --
    -- Read as the zone the object is in when the move is judged, which is CR
    -- 400.4a's "its previous zone" -- the same zone it remains in when the
    -- prohibition applies.
    origins :: Set.Set Zone.Zone
  }
  deriving (Eq, Ord, Show)
