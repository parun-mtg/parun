{-# LANGUAGE Safe #-}

module Parun.Types.Vanguard where

-- | CR 313.6 \/ 313.7: the two modifiers a vanguard card prints, which CR 902.4
-- and CR 902.5 turn into its owner's starting totals. ONE type carrying both,
-- since each vanguard card has both.
--
-- Signed: CR 107.1b's floor is applied where the sum is read
-- (Parun.Engine.Vanguard).
data Vanguard = MkVanguard
  { -- | CR 313.6: applied to the starting hand size and the maximum hand size of
    -- this card's owner, both normally seven (CR 902.5, CR 902.5b).
    handModifier :: Integer,
    -- | CR 313.7: applied to the starting life total of this card's owner,
    -- normally twenty (CR 902.4).
    lifeModifier :: Integer
  }
  deriving (Eq, Ord, Show)
