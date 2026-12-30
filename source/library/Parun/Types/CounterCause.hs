{-# LANGUAGE Safe #-}

module Parun.Types.CounterCause where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 614.1 / 614.16: how a counter placement came about: WHO is putting the
-- counters, and whether an EFFECT is what put them.
--
-- Printed clauses split on both. CR 614.16's own subject is an effect, and a
-- turn-based action is none (CR 609.1), so Doubling Season does not double the
-- lore counter CR 715.3c hands a Saga. Vorinclex, Monstrous Raider names a
-- PLAYER ("if you would put"), and CR 715.3c has a player put that counter, so
-- it does reach it.
--
-- Carried into Parun.Engine.Event.Core.putCounters, because nothing about a
-- proposed placement says where it came from. The putter is not the receiving
-- permanent's controller whenever one player puts a counter on another's
-- permanent, so only the caller knows.
data CounterCause
  = -- | A resolving spell or ability's effect (CR 609.1), or another replacement
    -- or prevention effect -- CR 614.16's two admitted causes, which it treats
    -- alike. Parun.Engine.Resolve.Arms.Counters' putCounters and proliferate
    -- are the first kind; CR 715.3a's Saga entry and CR 702.136a's riot are the
    -- second.
    ByEffect PlayerId.PlayerId
  | -- | A player paying a cost (CR 601.2h, CR 508.1j \/ 509.1f, CR 118.12):
    -- no effect, so CR 614.16's rows do not reach it, but a clause naming a
    -- player does, and what one changes is then that row's effect's
    -- (docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md).
    ByPayment PlayerId.PlayerId
  | -- | A rule, acting on its own -- CR 715.3c's turn-based action is the only one
    -- today, and its player is that rule's "that player". Not an effect, so CR
    -- 614.16's rows do not reach it; still a player putting counters, so a clause
    -- naming a player does.
    ByRule PlayerId.PlayerId
  deriving (Eq, Ord, Show)

-- | The player putting the counters, which every constructor names (see above).
--
-- The type's own projection and not cross-type logic: it is what lets a caller
-- carrying a cause -- Parun.Engine.Blight.blight -- take the one argument rather
-- than a cause and a redundant player that could disagree with it.
putter :: CounterCause -> PlayerId.PlayerId
putter cause = case cause of
  ByEffect pid -> pid
  ByPayment pid -> pid
  ByRule pid -> pid
