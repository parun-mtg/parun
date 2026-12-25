{-# LANGUAGE Safe #-}

module Parun.Types.ReselectedAttack where

import qualified Data.Set as Set
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.PlayerRef as PlayerRef

-- | What an already attacking creature an effect moves is now attacking (CR 508.7).
data ReselectedAttack
  = -- | CR 508.7: what the resolving controller may reselect, among these kinds
    -- (Capricopian's "which player", Portal Mage's "which player or permanent").
    Among (Set.Set AttackTargetKind.AttackTargetKind)
  | -- | CR 508.7: this player, stated by the effect (Portal Manipulator).
    ThatPlayer PlayerRef.PlayerRef
  deriving (Eq, Ord, Show)
