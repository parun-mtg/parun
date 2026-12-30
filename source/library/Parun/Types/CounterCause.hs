{-# LANGUAGE Safe #-}

module Parun.Types.CounterCause where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 614.1 / 614.16: how a counter placement came about: WHO is putting the
-- counters, and whether an EFFECT is what put them.
--
-- Printed clauses split on both: CR 614.16's own subject is an effect, and a
-- turn-based action is none (CR 609.1), while "if you would put" names a
-- player. Only the caller knows either, the putter not always being the
-- receiving permanent's controller.
data CounterCause
  = -- | A spell's or ability's effect (CR 609.1), or another replacement or prevention effect's.
    ByEffect PlayerId.PlayerId
  | -- | A player paying a cost (CR 601.2h, CR 118.12): no effect, so CR 614.16 doesn't reach it.
    --
    -- What another row changes is then that row's effect's
    -- (docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md).
    ByPayment PlayerId.PlayerId
  | -- | A rule acting on its own (CR 715.3c, 120.3d): no effect, though a player puts the counters.
    ByRule PlayerId.PlayerId
  deriving (Eq, Ord, Show)

-- | The player putting the counters, which every constructor names.
putter :: CounterCause -> PlayerId.PlayerId
putter cause = case cause of
  ByEffect pid -> pid
  ByPayment pid -> pid
  ByRule pid -> pid
