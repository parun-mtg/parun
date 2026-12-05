{-# LANGUAGE Safe #-}

module Parun.Types.RiderObligation where

-- | CR 615.5: whether a prevention's additional effect is instructed (Brace for
-- Impact's "put a +1/+1 counter") or allowed (Channel Harm's "you may have
-- Channel Harm deal that much damage"). Parun.Types.CastObligation's shape,
-- for a prevention rider.
data RiderObligation
  = Mandatory
  | -- | CR 608.2d: the shield's controller chooses as the rider runs.
    Optional
  deriving (Bounded, Enum, Eq, Ord, Show)
