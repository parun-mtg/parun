{-# LANGUAGE Safe #-}

module Parun.Types.MorphVariant where

-- | CR 702.37a / 702.37b: WHICH of rule 702.37's two spellings a morph ability is
-- written in.
--
-- A field on Parun.Types.Keyword's Morph and not a second Keyword constructor:
-- Parun.Engine.Keyword.morphCosts and Parun.Engine.Cast's face-down gate read
-- morph through a case with a WILDCARD, so a `Megamorph` constructor would
-- compile clean and answer nothing.
--
-- Mega adds only CR 702.37b's +1/+1 counter as the permanent is turned face up,
-- a CR 614.1e replacement effect minted by
-- Parun.Engine.Keyword.mintedReplacementsFor.
data MorphVariant
  = Plain
  | Mega
  deriving (Bounded, Enum, Eq, Ord, Show)
