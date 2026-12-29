{-# LANGUAGE Safe #-}

module Parun.Types.AttackOption where

-- | CR 806.2b: which attack option a game uses, exactly one of three, or CR
-- 809.3c's, which the Emperor variant uses instead. A game without one
-- (@Nothing@ in Parun.Types.GameSettings.attackOption) plays by CR 506.2a and
-- CR 507.1's free choice of one opponent.
--
-- Leftward and Rightward rather than Left and Right, which are Prelude's
-- Either.
data AttackOption
  = -- | CR 802.2: every one of the attacking player's opponents is a defending
    -- player, so CR 507.1 chooses nobody.
    MultiplePlayers
  | -- | CR 803.1a: only the opponent seated immediately to the attacking
    -- player's left may be attacked. The Grand Melee default (CR 807.2b).
    Leftward
  | -- | CR 803.1b: the same, to the right.
    Rightward
  | -- | CR 809.3c: only an opponent seated immediately next to the attacking
    -- player, on either side, and CR 507.1 chooses between two. The Emperor
    -- variant's option.
    Adjacent
  deriving (Bounded, Enum, Eq, Ord, Show)
