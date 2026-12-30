{-# LANGUAGE Safe #-}

module Parun.Types.LosableDesignation where

import qualified Parun.Types.Designation as Designation

-- | A designation an effect says a permanent no longer has.
data LosableDesignation
  = -- | CR 701.60a and CR 723.3b: one of the marks Object.designations holds.
    Mark Designation.Designation
  | -- | CR 701.15b: goaded, by every player at once.
    Goaded
  deriving (Eq, Ord, Show)
