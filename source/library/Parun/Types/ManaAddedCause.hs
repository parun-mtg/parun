{-# LANGUAGE Safe #-}

module Parun.Types.ManaAddedCause where

-- | CR 605.5a: what added the mana, a trigger on it being a mana ability only
-- where an activated mana ability did.
data ManaAddedCause
  = -- | An activated mana ability (CR 605.3b).
    ManaAbility
  | -- | A spell or an ability resolving in the ordinary way (CR 608.2).
    Resolution
  | -- | CR 116.2c's special action.
    SpecialAction
  deriving (Bounded, Enum, Eq, Ord, Show)
