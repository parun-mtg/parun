{-# LANGUAGE Safe #-}

module Parun.Types.Sickness where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 302.6: a creature can't attack, or use an activated ability with the tap
-- or untap symbol, unless it has been under its controller's control
-- continuously since their most recent turn began. Only the tap half is
-- reachable: no cost component expresses the untap symbol (#204).
--
-- `Settled` names WHO the continuity claim is about, so that a thief does not
-- inherit the victim's settle (Control Magic). A reader asks `sickness obj ==
-- Settled pid` for the specific player whose turn and control are at issue.
--
-- Two writers: Engine.settleAll writes `Settled pid` as pid's turn begins for
-- everything pid controls, and Summoning.checkControlContinuity DROPS a
-- `Settled p` whose object p no longer controls. Control is DERIVED, so nothing
-- announces a change and the check samples wherever the board can change. It
-- never grants, so a stolen creature stays sick after control returns.
--
-- Everything else writes `Sick` (CR 400.7), save an object built directly onto
-- the stack or into the command zone, an ability or an emblem, which
-- Object.newSettled stamps `Settled` under its own controller: every reader is
-- battlefield-gated, so that value is inert.
data Sickness
  = Sick
  | Settled PlayerId.PlayerId
  deriving (Eq, Ord, Show)
