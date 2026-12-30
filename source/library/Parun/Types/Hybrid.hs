{-# LANGUAGE Safe #-}

module Parun.Types.Hybrid where

import qualified Parun.Types.ManaType as ManaType

-- | CR 107.4e's hybrid symbol: the two ways one symbol may be paid.

-- The order is what a card prints: @{W/U}@ and @{U/W}@ are the same symbol to
-- the rules (CR 202.2f) but not the same text.
data Hybrid = MkHybrid
  { left :: ManaType.ManaType,
    right :: ManaType.ManaType
  }
  deriving (Eq, Ord, Show)
