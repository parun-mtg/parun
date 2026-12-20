{-# LANGUAGE Safe #-}

module Parun.Types.RestrictedAction where

import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | Which game action a printed object prohibition
-- (Parun.Types.ObjectRestriction) forbids (CR 101.2).
data RestrictedAction
  = -- | It can't be sacrificed (CR 701.21a).
    Sacrifice
  | -- | It can't be turned face up (CR 116.2b, 708).
    TurnFaceUp
  | -- | It can't phase in (CR 702.26c).
    PhaseIn
  | -- | It can't transform, nor convert (CR 701.27a, 701.28g).
    Transform
  | -- | It can't gain the designation (CR 701.60a's "becomes suspected").
    BecomeDesignated Designation.Designation
  | -- | It can't be regenerated (CR 701.19c).
    Regenerate
  | -- | A player in this relation to the prohibition's controller can't gain
    -- control of it (CR 613.1b); Guardian Beast's "other players".
    GainControl PlayerRelation.PlayerRelation
  deriving (Eq, Ord, Show)
