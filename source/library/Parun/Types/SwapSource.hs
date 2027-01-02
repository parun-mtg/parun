{-# LANGUAGE Safe #-}

module Parun.Types.SwapSource where

-- | CR 706.2: where the number a RollModifier.Swap puts in place of a die's
-- result comes from, read off the permanent stating the modifier.
data SwapSource
  = -- | CR 701.12g: exchanged with the permanent's base power or base toughness.
    BasePowerOrToughness
  | -- | CR 706.8a: a result stored on the permanent, which stops being stored.
    StoredResult
  deriving (Bounded, Enum, Eq, Ord, Show)
