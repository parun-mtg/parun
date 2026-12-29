{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementOrigin where

-- | CR 614.15: whether a replacement effect is a self-replacement effect or one
-- of the "other replacement effects" the same rule orders behind them.
--
-- Provenance, not shape, so it rides the carrier
-- (Parun.Types.ActiveReplacement, Parun.Types.ReplacementCandidate) rather than
-- Parun.Types.ReplacementEffect: Galvanic Blast's "deals 4 damage instead" and
-- a static ability saying the same would be the identical DamageR value. A
-- permanent's static replacement ability is always Other (CR 604.2).
data ReplacementOrigin
  = SelfReplacement -- CR 614.15
  | Other -- CR 614.15's "other replacement effects"
  deriving (Bounded, Enum, Eq, Ord, Show)
