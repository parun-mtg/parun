{-# LANGUAGE Safe #-}

module Parun.Types.BecameAttacked where

import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 508.3b / CR 508.3e: something was attacked, and by whom.

-- The attacker is CR 508.1's declaring player, not TurnRegisters.activePlayer:
-- under the shared team turns option each player on the active team is an
-- attacking player (CR 805.10a).
data BecameAttacked = MkBecameAttacked
  { attacker :: PlayerId.PlayerId,
    target :: AttackTarget.AttackTarget
  }
  deriving (Eq, Ord, Show)
