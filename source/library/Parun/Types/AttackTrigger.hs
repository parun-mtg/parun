{-# LANGUAGE Safe #-}

module Parun.Types.AttackTrigger where

import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger

-- | CR 508.3: a trigger on attackers being declared, by the arity it fires at.
data AttackTrigger
  = -- | CR 508.3a: once per declared attacker.
    Attacker AttackerTrigger.AttackerTrigger
  | -- | CR 508.3b / 508.3e: once per target, or per attacking player and target.
    Attacked AttackedTrigger.AttackedTrigger
  | -- | CR 508.3c / 508.3d: once per declaration.
    Declaration DeclarationTrigger.DeclarationTrigger
  | -- | CR 702.22c: once per band declared with enough of these creatures in it.
    Banded AttackCount.AttackCount
  | -- | CR 508.3f / 509.3g: once per unblocked attacker or, batched, per attacking player.
    Unblocked UnblockedTrigger.UnblockedTrigger
  deriving (Eq, Ord, Show)
