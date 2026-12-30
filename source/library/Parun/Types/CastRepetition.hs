{-# LANGUAGE Safe #-}

module Parun.Types.CastRepetition where

import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.UpToCasts as UpToCasts

-- | How many of the cards a CR 608.2g offer names may be cast under it. @Once@
-- is a choice among the named cards and a single cast (CR 601.3); @AnyNumber@
-- repeats that choice over the cards still on offer until the caster declines.
data CastRepetition
  = Once
  | AnyNumber
  | -- | CR 202.3: @AnyNumber@ while the spells cast so far leave room for the next one's weight.
    WithinTotal TotalCap.TotalCap
  | -- | CR 608.2h: @AnyNumber@ capped at that many casts, and at a total as well where it has one.
    UpTo UpToCasts.UpToCasts
  | -- | CR 608.2d: @AnyNumber@, each card cast answering for a value of its own, in any order.
    OnePer OnePer.OnePer
  deriving (Eq, Ord, Show)
