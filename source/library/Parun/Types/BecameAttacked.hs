{-# LANGUAGE Safe #-}

module Parun.Types.BecameAttacked where

import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 508.3b / CR 508.3e: something was attacked, and by whom.

-- Both sides ride one payload because CR 508.3e's "[a player] attacks [another
-- player]" reads them together, once per target.
--
-- The attacker is CR 508.1's declaring player, read off the event rather than
-- off TurnRegisters.activePlayer: under the shared team turns option each
-- player on the active team is an attacking player (CR 805.10a).
data BecameAttacked = MkBecameAttacked
  { attacker :: PlayerId.PlayerId,
    target :: AttackTarget.AttackTarget
  }
  deriving (Eq, Ord, Show)
