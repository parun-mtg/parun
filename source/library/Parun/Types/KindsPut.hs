{-# LANGUAGE Safe #-}

module Parun.Types.KindsPut where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 122.1: which of the kinds a Parun.Types.PutCounterOfEachKind reads it
-- puts a counter of.
data KindsPut
  = -- | A counter of each.
    Every
  | -- | For each kind, a counter of it or of one of these, or none (CR 608.2d).
    MayEach [CounterKind.CounterKind Keyword.Keyword]
  | -- | A counter of one kind the controller picks (CR 608.2d).
    OneChosen
  deriving (Eq, Ord, Show)
