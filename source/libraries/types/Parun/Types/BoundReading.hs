{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.BoundReading where

import qualified Data.Data as Data

-- | Which incarnation of a bound object Parun.Types.Scope's OverBound counts and
-- Parun.Types.Filter's HoldsBoundAtLeast reads the holder of.
data BoundReading
  = -- | CR 400.7j: the object the slot holds, wherever it wound up.
    AsBound
  | -- | CR 608.2h: the object a bound arrival was before the move that made it,
    -- read by last known information; Flood of Tears' "nontoken permanents you
    -- control" returned to hand.
    BeforeMove
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
