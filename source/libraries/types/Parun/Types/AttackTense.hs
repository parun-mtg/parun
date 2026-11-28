module Parun.Types.AttackTense where

-- | Whether PlayerRef.AttackedByBound reads whom an attacker is attacking or
-- whom it attacked. Bounded and Enum for the tests' sweeps.
data AttackTense
  = -- | CR 508.1b / 506.4: whom it is attacking now, off the live combat record (Capricopian).
    Attacking
  | -- | CR 508.1a / 508.1b: whom it was declared attacking this turn, any combat (Angel of Destiny).
    AttackedThisTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
