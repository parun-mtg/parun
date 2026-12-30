{-# LANGUAGE Safe #-}

module Parun.Types.PhaseSelector where

import qualified Parun.Types.Phase as Phase

-- | CR 500.1: one step or phase of a turn, as a skip, an activation or casting
-- window, an expiry or an extra turn's own skips names it.
--
-- `Step` carries a schedule entry: one step, or a main phase, which has none
-- (CR 505.2). The other arms are the stepped phases. A main phase gets no arm,
-- so that every namable window has exactly one spelling: values are compared by
-- equality.
data PhaseSelector
  = Step Phase.Phase
  | BeginningPhase
  | CombatPhase
  | EndingPhase
  deriving (Eq, Ord, Show)
