{-# LANGUAGE Safe #-}

module Parun.Types.CostRole where

-- | CR 118.8 / 118.9: whether a cost component is paid as an additional cost, or as part of the alternative cost another effect applied.
data CostRole
  = -- | CR 118.8: one a printed ability states, and so one a linked ability may ask after (CR 607.2i).
    Additional
  | -- | CR 118.9: part of an alternative cost another object's effect offered.
    Alternative
  deriving (Bounded, Enum, Eq, Ord, Show)
