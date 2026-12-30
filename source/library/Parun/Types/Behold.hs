{-# LANGUAGE Safe #-}

module Parun.Types.Behold where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.CostComponent's Behold arm: CR 701.4a as a cost,
-- beholding exactly this many DISTINCT objects the Filter admits.
--
-- Parametric in the keyword for the Filter it carries.
data Behold keyword = MkBehold
  { count :: Natural.Natural,
    whichObjects :: Filter.Filter keyword,
    -- | CR 601.2h: a subtype chosen before beholding, for Filter.HasChosenSubtype to read.
    --
    -- A cast cost's alone: on an activation it would overwrite the source's own
    -- choice.
    chosenType :: Maybe SubtypeFamily.SubtypeFamily,
    -- | CR 701.4a: whose owned cards join: the hand's, revealed, or exile's, unrevealed (CR 118.8).
    cardZone :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
