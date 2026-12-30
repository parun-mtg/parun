{-# LANGUAGE Safe #-}

module Parun.Types.CastObligation where

-- | CR 608.2g's two limbs: whether a cast a resolving effect offers is one the
-- caster may decline (@Optional@), or one they take if able (@Mandatory@).
--
-- Mandatory does NOT mean the cast always happens: rule 601.3's prohibitions
-- and an unpayable cost still stop it, and CR 118.8c hands the question back
-- where a mandatory additional cost names cards of a stated quality in a hidden
-- zone.
data CastObligation
  = Mandatory
  | Optional
  deriving (Bounded, Enum, Eq, Ord, Show)
