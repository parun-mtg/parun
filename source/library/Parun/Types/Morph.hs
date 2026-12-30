{-# LANGUAGE Safe #-}

module Parun.Types.Morph where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.MorphVariant as MorphVariant

-- | CR 702.37e's cost to turn the permanent face up, and whether it is a
-- megamorph cost (CR 702.37b).
data Morph keyword = MkMorph
  { cost :: Cost.Cost keyword,
    variant :: MorphVariant.MorphVariant
  }
  deriving (Eq, Ord, Show)
