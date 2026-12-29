{-# LANGUAGE Safe #-}

module Parun.Types.TriggerLimit where

import qualified Parun.Types.SpentOn as SpentOn

-- | The printed riders "This ability triggers only once each turn", "This
-- ability triggers only once" and "Do this only once each turn", as a property
-- of the ABILITY rather than of the trigger event.
--
-- No comprehensive rule covers the first two; CR 702.179d merely prints the
-- per-turn one. CR 603.2h is the third: the ability triggers only while its
-- instruction has not been taken that turn.
--
-- Not Parun.Types.TriggerFrequency, which narrows a trigger EVENT ("attacks for
-- the first time each turn"): an ability gained after the turn's first matching
-- event still triggers under this rider (Cursed Wombat's ruling of 2024-06-07)
-- and not under that narrowing (Attended Healer's ruling of 2020-09-25).
data TriggerLimit
  = -- | The ability triggers on every occurrence of its trigger event
    -- (CR 603.2c). Every printing but the riders' bearers.
    Unlimited
  | -- | A limit renewed each turn, spent by what the payload names.
    PerTurn SpentOn.SpentOn
  | -- | At most one triggering per game. Spent on TRIGGERING like the arm above,
    -- and over a record that outlives the turn handoff
    -- (Parun.Types.History.triggeredThisGame).
    OncePerGame
  deriving (Eq, Ord, Show)
