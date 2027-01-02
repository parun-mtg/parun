{-# LANGUAGE Safe #-}

module Parun.Types.CommanderChange where

-- | CR 903.3: what becomes of the designation of the cards a
-- Parun.Types.ChangeCommander names.
data CommanderChange
  = -- | Each becomes a commander of its owner, beside those they have.
    Joins
  | -- | Each does, and its owner's other commanders are commanders no longer.
    Replaces
  | -- | Each is a commander no longer.
    Ends
  deriving (Bounded, Enum, Eq, Ord, Show)
