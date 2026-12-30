{-# LANGUAGE Safe #-}

module Parun.Types.Vanguard where

-- | CR 313.6 / 313.7: the two modifiers a vanguard card prints. Signed:
-- CR 107.1b's floor is applied where the sum is read (Parun.Engine.Vanguard).
data Vanguard = MkVanguard
  { -- | CR 313.6: applied to its owner's starting and maximum hand size (CR 902.5, CR 902.5b).
    handModifier :: Integer,
    -- | CR 313.7: applied to its owner's starting life total (CR 902.4).
    lifeModifier :: Integer
  }
  deriving (Eq, Ord, Show)
