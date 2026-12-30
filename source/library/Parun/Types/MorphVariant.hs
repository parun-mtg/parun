{-# LANGUAGE Safe #-}

module Parun.Types.MorphVariant where

-- | CR 702.37a / 702.37b: which of rule 702.37's two spellings a morph ability is written in.
--
-- Not a second Keyword constructor: Parun.Engine.Keyword.morphCosts reads Morph
-- through a wildcard, and would answer nothing for one.
data MorphVariant
  = Plain
  | Mega
  deriving (Bounded, Enum, Eq, Ord, Show)
