{-# LANGUAGE Safe #-}

module Parun.Types.Transformed where

import qualified Data.Set as Set
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 701.27a: a permanent turned over -- which permanent, and what it turned
-- into.

-- The characteristics are the projected ones the instant the turn finished
-- (CR 701.27f): the trigger scan runs later, and a permanent can turn twice in
-- one resolution.
--
-- The controller and the attachments' ids are from immediately after the event
-- too (CR 603.10): by the scan, CR 704.5n may have detached Neglected Heirloom.
data Transformed = MkTransformed
  { object :: ObjectId.ObjectId,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics,
    controller :: Maybe PlayerId.PlayerId,
    attachments :: Set.Set ObjectId.ObjectId,
    -- | CR 611.3a: the failed "as long as" clauses of abilities `characteristics` carries unasked.
    --
    -- (data/scenarios/transform's Synthetic Turnabout Audit pair)
    lapsedGrants :: Set.Set Condition.Condition
  }
  deriving (Eq, Ord, Show)
