{-# LANGUAGE Safe #-}

module Parun.Types.PlayerDesignationTally where

import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's HasPlayerDesignation arm: whether a
-- player has one of CR 702.131c's and CR 702.195b's marks.
data PlayerDesignationTally = MkPlayerDesignationTally
  { player :: PlayerRef.PlayerRef,
    designation :: PlayerDesignation.PlayerDesignation
  }
  deriving (Eq, Ord, Show)
