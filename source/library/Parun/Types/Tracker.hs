{-# LANGUAGE Safe #-}

module Parun.Types.Tracker where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SoleDesignation as SoleDesignation

-- | A gameplay tracker that is no object, and so a target no zone holds
-- (docs/decisions/which-designations-are-gameplay-trackers.md).
data Tracker
  = -- | CR 726.1 / 727.1: the monarchy or the initiative, whoever holds it.
    Sole SoleDesignation.SoleDesignation
  | -- | CR 702.131c: this player's city's blessing.
    CitysBlessing PlayerId.PlayerId
  | -- | CR 732.1: the game's day or night, one tracker whichever it is.
    DayAndNight
  deriving (Eq, Ord, Show)
