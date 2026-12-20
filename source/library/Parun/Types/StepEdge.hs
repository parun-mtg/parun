{-# LANGUAGE Safe #-}

module Parun.Types.StepEdge where

-- | CR 611.2a: which edge of a named player's next step ends a duration.
data StepEdge
  = -- | CR 611.2a: as the step begins: "until its controller's next untap step"
    -- (Orcish Farmer).
    Begins
  | -- | CR 611.2a: as the step ends: "until the end of your next upkeep"
    -- (Halfdane).
    Ends
  deriving (Bounded, Enum, Eq, Ord, Show)
