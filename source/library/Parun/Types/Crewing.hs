{-# LANGUAGE Safe #-}

module Parun.Types.Crewing where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 702.122c's "crewed by" relation for one crew activation: the Vehicle,
-- and the creatures tapped to pay that activation's cost.
data Crewing = MkCrewing
  { vehicle :: ObjectId.ObjectId,
    -- | CR 702.122b: the creatures tapped to pay the cost of THAT crew ability.
    crewedBy :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
