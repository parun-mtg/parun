{-# LANGUAGE Safe #-}

module Parun.Types.AttackerDeclared where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 508.1: a creature was declared attacking.

-- `count`, how many creatures the declaration named, is carried rather than
-- counted out of the log: CR 702.83b scopes "alone" to a combat phase while the
-- log is cleared per TURN.
--
-- `defender` is CR 508.5's defending player and `target` CR 508.1b's
-- announcement. Neither derives from the other: a battle's protector
-- (CR 310.9d) is a seat the target does not name, and CR 506.4c can take the
-- announced permanent out of combat.
--
-- `attackingPlayer` is the creature's controller as it was declared, who need
-- not be the active player under shared team turns (CR 805.10a).
--
-- `snapshot` is taken after CR 508.1k, for a later look back (CR 608.2i).
data AttackerDeclared = MkAttackerDeclared
  { attacker :: ObjectId.ObjectId,
    defender :: PlayerId.PlayerId,
    target :: AttackTarget.AttackTarget,
    count :: Natural.Natural,
    attackingPlayer :: PlayerId.PlayerId,
    snapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
