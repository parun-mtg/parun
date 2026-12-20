{-# LANGUAGE Safe #-}

module Parun.Types.ProhibitedCost where

-- | Which activation costs an activation prohibition (CR 602.5),
-- Parun.Types.Filter.HasActivatedAbility or
-- Parun.Types.ActivationCriteria.whichCost reaches.
data ProhibitedCost
  = -- | Any cost: Arrest's "its activated abilities can't be activated".
    EveryCost
  | -- | A cost with CR 107.5's tap symbol: Serra Bestiary's "its activated
    -- abilities with {T} in their costs".
    WithTapSymbol
  deriving (Bounded, Enum, Eq, Ord, Show)
