{-# LANGUAGE Safe #-}

module Parun.Types.PairwiseFrame where

-- | CR 509.1b / 509.3 / 109.5: which object a filter over one end of a block
-- pair is read from -- its "this creature" and its "you".
data PairwiseFrame
  = -- | The creature at the pair's other end (CR 701.54c's attacker, No Quarter's blocker or attacker).
    Counterpart
  | -- | The permanent stating the restriction or trigger (Champion of Lambholt).
    Source
  deriving (Bounded, Enum, Eq, Ord, Show)
