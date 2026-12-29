{-# LANGUAGE Safe #-}

module Parun.Types.AttackerDeclared where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 508.1: a creature was declared attacking, whom it is attacking, what it
-- was announced at, how many creatures that declaration named, the attacking
-- player who declared it, and the creature as it attacked.

-- The count is carried rather than counted out of the log, because CR 702.83b
-- scopes "alone" to a combat phase while the log is cleared per TURN.
--
-- `defender` is CR 508.5's defending player and `target` CR 508.1b's
-- announcement (CR 508.3a). Neither derives from the other: a battle's
-- protector (CR 310.9d) is a seat the target does not name, and CR 506.4c can
-- take the announced permanent out of combat while the creature stays in it.
--
-- `attackingPlayer` is the creature's controller as it was declared, which the
-- shared team turns option can make other than the active player (CR 805.10a,
-- 805.10c).
--
-- `snapshot` is read as the declaration is recorded, after CR 508.1k, for a
-- later look back at it: Desert Were-Worm's "total power" (its ruling of
-- 2026-06-29), CR 608.2i's "attacked with a Hero this turn".
data AttackerDeclared = MkAttackerDeclared
  { attacker :: ObjectId.ObjectId,
    defender :: PlayerId.PlayerId,
    target :: AttackTarget.AttackTarget,
    count :: Natural.Natural,
    attackingPlayer :: PlayerId.PlayerId,
    snapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
