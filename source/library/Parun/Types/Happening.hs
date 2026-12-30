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
  | -- | CR 508.1a: it was declared as an attacker, not put in attacking (CR 508.4).
    Attacked
  | -- | CR 702.140d: a mutating creature spell merged with it.
    Mutated
  | -- | CR 701.19a: it regenerated.
    Regenerated
  | -- | CR 903.8: it was cast from the command zone, counted per commander card (CR 903.3).
    CastFromCommandZone
  deriving (Eq, Ord, Show)
