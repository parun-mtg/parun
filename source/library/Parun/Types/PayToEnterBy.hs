{-# LANGUAGE Safe #-}

module Parun.Types.PayToEnterBy where

-- | What Parun.Types.PayToEnter gives up so the permanent enters.
data PayToEnterBy
  = -- | CR 701.21a: sacrifice the permanents, mandatory.
    Sacrificing
  | -- | CR 701.9a: the controller may discard the cards from their hand.
    MayDiscarding
  deriving (Bounded, Enum, Eq, Ord, Show)
