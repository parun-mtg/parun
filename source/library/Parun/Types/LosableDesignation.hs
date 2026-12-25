{-# LANGUAGE Safe #-}

module Parun.Types.LosableDesignation where

import qualified Parun.Types.Designation as Designation

-- | What Parun.Types.Undesignate takes away: a designation an effect says a
-- permanent no longer has.
data LosableDesignation
  = -- | CR 701.60a and CR 723.3b: one of the marks Object.designations holds.
    Mark Designation.Designation
  | -- | CR 701.15b: goaded, by every player at once; not a
    -- Parun.Types.Designation, whose haddock says why.
    Goaded
  deriving (Eq, Ord, Show)
