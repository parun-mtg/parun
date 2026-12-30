{-# LANGUAGE Safe #-}

module Parun.Types.ManaRetention where

-- | CR 106.4: whether the player loses this mana as a step or phase ends.
--
-- (Parun.ManaSourceSpec's Synthetic Lasting Spring group)
data ManaRetention
  = -- | CR 500.5: the mana empties as the step or phase ends.
    Ordinary
  | -- | CR 514.2: the mana stays until the turn ends, then empties at the next boundary (CR 500.5).
    UntilEndOfTurn
  | -- | CR 500.5a / 511.2: the mana stays through every combat step, until the combat phase ends.
    UntilEndOfCombat
  deriving (Bounded, Enum, Eq, Ord, Show)
