{-# LANGUAGE Safe #-}

module Parun.Types.CastObligation where

-- | CR 608.2g's two limbs: whether a cast a resolving effect offers is one the
-- caster may decline (@Optional@, CR 310.12b's "you may cast it"), or one they
-- take if able (@Mandatory@, Wild Evocation).
--
-- Mandatory does NOT mean the cast always happens: rule 601.3's prohibitions
-- and an unpayable cost still stop it, and CR 118.8c hands the question back
-- where a mandatory additional cost names cards of a stated quality in a hidden
-- zone.
--
-- NOT Parun.Types.Optionality, which is CR 603.5's printed "may" over a
-- CLAUSE's instructions and names the player it asks.
data CastObligation
  = Mandatory
  | Optional
  deriving (Bounded, Enum, Eq, Ord, Show)
