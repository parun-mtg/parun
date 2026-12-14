{-# LANGUAGE Safe #-}

module Parun.Types.TargetStance where

-- | Which way a Parun.Types.TargetRestriction bears on CR 601.2c's choice of
-- targets: the affected objects can't be chosen, or one of them must be.
data TargetStance
  = -- | CR 115 / 101.2: the affected objects can't be the targets (Dense
    -- Foliage).
    CantBeChosen
  | -- | CR 601.2c: at least one affected object must be chosen if able
    -- (Standard Bearer).
    OneMustBeChosen
  deriving (Bounded, Enum, Eq, Ord, Show)
