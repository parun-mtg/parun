{-# LANGUAGE Safe #-}

module Parun.Types.PhaseSelector where

import qualified Parun.Types.Phase as Phase

-- | CR 500.1: one step or phase of a turn, as a skip (Parun.Types.SkipWindow),
-- an activation or casting window, an expiry or an extra turn's own skips
-- names it. Compared by equality, so a value that names a phase can never be
-- confused with one that names a step of it.
--
-- `Step` carries a schedule entry: one step, or a main phase, which has none
-- (CR 505.2). The other three arms are CR 500.1's stepped phases, which no
-- Phase value can name whole. None for either main phase, so that every namable
-- window has exactly one spelling.
data PhaseSelector
  = Step Phase.Phase
  | BeginningPhase
  | CombatPhase
  | EndingPhase
  deriving (Eq, Ord, Show)
