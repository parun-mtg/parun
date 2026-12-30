{-# LANGUAGE Safe #-}

module Parun.Types.DeclaredRole where

import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BlockRoads as BlockRoads

-- | CR 508.1a / 509.1a: what a creature was declared as earlier this turn.
-- `partner` is asked of a block partner as it was when the block was made
-- (CR 509.3f); `player` is how an attack's defending and attacking players are
-- named.
data DeclaredRole player partner
  = -- | CR 508.1a: attacked this kind of thing (CR 508.1b), this defending player, by this player.
    Attacked (Maybe AttackTargetKind.AttackTargetKind) (Maybe player) (Maybe player)
  | -- | CR 509.1a: declared as a blocker; with Just, of a matching attacker (CR 509.3b).
    Blocked (Maybe partner)
  | -- | CR 509.1h: an attacker that became blocked; with Just, by a matching creature (CR 509.3d).
    BlockedBy (Maybe (BlockRoads.BlockRoads, partner))
  | -- | CR 702.154c: an attacker whose enlist cost was paid by tapping a creature (CR 508.1g).
    Enlisted
  deriving (Eq, Ord, Show)
