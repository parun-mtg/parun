{-# LANGUAGE Safe #-}

module Parun.Types.Sickness where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 302.6: whether an object has been under a player's control continuously
-- since that player's most recent turn began. `Settled` names the player, so a
-- thief doesn't inherit the victim's settle.
--
-- Control is derived, so nothing announces a change:
-- Parun.Engine.Summoning.checkControlContinuity samples the board and drops a
-- `Settled` that no longer holds. It never grants one, so a stolen creature
-- stays sick after control returns.
data Sickness
  = Sick
  | Settled PlayerId.PlayerId
  deriving (Eq, Ord, Show)
