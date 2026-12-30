{-# LANGUAGE Safe #-}

module Parun.Types.RevealObligation where

-- | CR 603.11: whether a draw-time reveal's static half instructs the reveal or allows it.
data RevealObligation
  = Mandatory
  | -- | CR 121.9: the player looks at the card before choosing.
    Optional
  deriving (Bounded, Enum, Eq, Ord, Show)
