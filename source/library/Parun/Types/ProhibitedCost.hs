{-# LANGUAGE Safe #-}

module Parun.Types.ProhibitedCost where

-- | Which activation costs Parun.Types.Filter.HasActivatedAbility or
-- Parun.Types.ActivationCriteria.whichCost reaches.
data ProhibitedCost
  = -- | Any cost.
    EveryCost
  | -- | A cost with CR 107.5's tap symbol.
    WithTapSymbol
  | -- | A cost without CR 107.5's tap symbol.
    WithoutTapSymbol
  deriving (Bounded, Enum, Eq, Ord, Show)
