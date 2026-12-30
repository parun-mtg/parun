{-# LANGUAGE Safe #-}

module Parun.Types.PhaseAnchor where

-- | CR 500.8: the phase an effect adds phases directly after.
data PhaseAnchor
  = -- | The phase the effect resolves in ("after this phase").
    ThisPhase
  | -- | CR 505.1: the main phase the effect resolves in, and no phase outside one.
    ThisMainPhase
  | -- | CR 505.1b: the turn's second main phase, counting those that have occurred this turn.
    SecondMainPhase
  deriving (Bounded, Enum, Eq, Ord, Show)
