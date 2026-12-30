{-# LANGUAGE Safe #-}

module Parun.Types.CounterRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 101.2 / CR 122.6: one printed COUNTER PROHIBITION, an effect saying
-- counters "can't be put on" an object, or "can't be removed from" one.
--
-- CR 122.6 says WHICH placements the phrase reaches: counters put on the object
-- while it is on the battlefield, and counters it is given as it enters. A
-- PLACEMENT on either road consults this ahead of CR 616.1's loop (CR 614.17c),
-- at Parun.Engine.Event.Core.putCountersTogether and
-- Parun.Engine.Replacement.matchingEnteringCounters; CR 122.5 reads it too, in
-- Parun.Engine.Resolve.Arms.Counters.moveCounters. A REMOVAL (CR 122.1) is
-- refused at Parun.Engine.Event.Counters.removeCountersPure, and what offers
-- one reads Parun.Engine.CounterRestriction.removable.
--
-- NOT a Parun.Types.ReplacementEffect (CR 614.17): "can't" leaves no event to
-- replace.
--
-- Outside the layer system for Parun.Types.EntryRestriction's reason (CR
-- 613.11, 101.2a).
--
-- A prohibition scoped to a PLAYER ("players can't get counters") is
-- Parun.Types.PlayerEffect's CantGetCounters.
--
-- Gathered LIVE from the battlefield on every placement or removal and never
-- captured. Parun.Engine.CounterRestriction is the only rules module that may
-- interpret it.
data CounterRestriction = MkCounterRestriction
  { -- | What can't be done with the counters.
    --
    -- Unprinted: a removal refused for any kind but a stun counter, which
    -- damage (CR 120.3c, 120.3h), CR 606.6's loyalty cost and what a removed
    -- counter prevents or replaces (CR 122.1c) would each have to answer.
    -- Parun.CardSpec's "no card forbids removing any but a stun counter"
    -- keeps it out of card data.
    act :: CounterAct.CounterAct,
    -- | Which objects the prohibition covers. An Affected, not a bare
    -- ObjectId, so the set is re-derived on every ask -- the field name
    -- every sibling restriction spells, and for its reason: it names the
    -- RESTRICTED objects, never something they act on.
    affected :: Affected.Affected,
    -- | Which KIND of counter the prohibition refuses, or Nothing for every
    -- kind. A card naming two kinds prints two rows.
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
