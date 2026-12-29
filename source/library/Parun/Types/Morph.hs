{-# LANGUAGE Safe #-}

module Parun.Types.Morph where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.MorphVariant as MorphVariant

-- | The payload of Parun.Types.Keyword's Morph arm: CR 702.37e's cost to turn
-- the permanent face up, and which of rule 702.37's two spellings the ability
-- is written in, since a megamorph cost is a morph cost (CR 702.37b).
--
-- Parametric in the keyword for Parun.Types.Cycling's reason. Only
-- @Morph Keyword.Keyword@ is ever written.
data Morph keyword = MkMorph
  { cost :: Cost.Cost keyword,
    variant :: MorphVariant.MorphVariant
  }
  deriving (Eq, Ord, Show)
