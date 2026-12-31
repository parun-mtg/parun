{-# LANGUAGE Safe #-}

module Parun.Types.PlanarDieRolled where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.PlayerId as PlayerId

-- | The payload of Parun.Types.GameEvent's PlanarDieRolled arm: CR 901.9's
-- roll, who rolled, its result (CR 706.2) and what rolled it. No face for a
-- reroll, which modifies that result (CR 706.2b;
-- docs/decisions/which-face-of-a-rerolled-planar-die-a-trigger-reads.md).
data PlanarDieRolled = MkPlanarDieRolled
  { roller :: PlayerId.PlayerId,
    face :: Maybe PlanarDieFace.PlanarDieFace,
    cause :: PlanarRollCause.PlanarRollCause,
    -- | Its place among its roller's dice this turn, as DieResult.nth; none for a reroll.
    nth :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
