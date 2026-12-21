{-# LANGUAGE Safe #-}

module Parun.Types.Happening where

import qualified Parun.Types.AbilityAct as AbilityAct

-- | Which happening to the object it is evaluated against a
-- Parun.Types.TimesHappened counts.
data Happening
  = -- | What happened to the ability that object is.
    ToAbility AbilityAct.AbilityAct
  | -- | CR 701.26a: it became tapped.
    BecameTapped
  | -- | CR 508.1a: it was declared as an attacker, which a creature put onto
    -- the battlefield attacking never was (CR 508.4).
    Attacked
  | -- | CR 702.140d: a mutating creature spell merged with it.
    Mutated
  | -- | CR 701.19a: it regenerated, a regeneration shield replacing its
    -- destruction.
    Regenerated
  | -- | CR 903.8: it was cast from the command zone, counted per commander card
    -- (CR 903.3) rather than per object.
    CastFromCommandZone
  deriving (Eq, Ord, Show)
