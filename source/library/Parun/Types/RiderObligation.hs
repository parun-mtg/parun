{-# LANGUAGE Safe #-}

module Parun.Types.RiderObligation where

-- | CR 615.5: whether a prevention's additional effect is instructed or allowed.
data RiderObligation
  = Mandatory
  | -- | CR 608.2d: the shield's controller chooses as the rider runs.
    Optional
  deriving (Bounded, Enum, Eq, Ord, Show)
