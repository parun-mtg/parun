{-# LANGUAGE Safe #-}

module Parun.Types.ExtraPhase where

-- | CR 500.8: one phase an effect adds to a turn. A whole PHASE, never a step:
-- Parun.Engine.Turn.expandExtraPhase inserts the steps each is made of.
data ExtraPhase
  = -- | CR 501.1's three steps.
    ExtraBeginning
  | -- | CR 500.10: a beginning phase holding only its upkeep step, what an
    -- added upkeep step after a phase is.
    ExtraUpkeep
  | -- | CR 506.1's five steps.
    ExtraCombat
  | -- | CR 505.1a: an added main phase is a POSTCOMBAT main phase.
    ExtraMain
  deriving (Bounded, Enum, Eq, Ord, Show)
