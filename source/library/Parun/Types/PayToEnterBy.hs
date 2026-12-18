{-# LANGUAGE Safe #-}

module Parun.Types.PayToEnterBy where

-- | What Parun.Types.PayToEnter gives up so the permanent enters, each its
-- printed shape: no card makes the sacrifice optional or the discard mandatory.
data PayToEnterBy
  = -- | CR 701.21a: sacrifice the permanents, mandatory (Heart of Yavimaya).
    Sacrificing
  | -- | CR 701.9a: the controller may discard the cards from their hand (Mox Diamond).
    MayDiscarding
  deriving (Bounded, Enum, Eq, Ord, Show)
