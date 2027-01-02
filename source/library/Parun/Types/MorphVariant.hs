{-# LANGUAGE Safe #-}

module Parun.Types.MorphVariant where

-- | CR 702.37a / 702.37b: which spelling a morph ability is written in.
--
-- Not a second Keyword constructor: Parun.Engine.Keyword.morphCosts reads Morph
-- through a wildcard, and would answer nothing for one.
data MorphVariant
  = Plain
  | Mega
  | -- | Flavor Disaster's negamorph, megamorph with a -1/-1 counter (its rulings, 2024-11-08).
    Nega
  | -- | Spellmorph Raise Dead's spellmorph: cast from the battlefield for the cost, never turned up.
    Spell
  deriving (Bounded, Enum, Eq, Ord, Show)
