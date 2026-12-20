{-# LANGUAGE Safe #-}

module Parun.Types.ProhibitedCost where

-- | Which activation costs Parun.Types.Filter.HasActivatedAbility or
-- Parun.Types.ActivationCriteria.whichCost reaches.
data ProhibitedCost
  = -- | Any cost: Arrest's "its activated abilities can't be activated".
    EveryCost
  | -- | A cost with CR 107.5's tap symbol: Serra Bestiary's "its activated
    -- abilities with {T} in their costs".
    WithTapSymbol
  | -- | A cost without CR 107.5's tap symbol: Haunting Wind's "an artifact's
    -- ability without {T} in its activation cost".
    WithoutTapSymbol
  deriving (Bounded, Enum, Eq, Ord, Show)
