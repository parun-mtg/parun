{-# LANGUAGE Safe #-}

module Parun.Types.KindsPut where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 122.1: which of the kinds a Parun.Types.PutCounterOfEachKind reads it
-- puts a counter of.
data KindsPut
  = -- | A counter of each: Exotic Pets' "for each kind of counter".
    Every
  | -- | For each kind, a counter of it or of one of these, or none: Bribe Taker's "you may put your choice of a +1/+1 counter or a counter of that kind" (CR 608.2d).
    MayEach [CounterKind.CounterKind Keyword.Keyword]
  | -- | A counter of one kind the controller picks: Contractual Safeguard's "choose a kind of counter" (CR 608.2d).
    OneChosen
  deriving (Eq, Ord, Show)
