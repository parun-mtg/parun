{-# LANGUAGE Safe #-}

module Parun.Types.ChosenCounters where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter

-- | The counters, of this kind, go on one permanent the Filter admits, chosen
-- by the payer (CR 118.1).
data ChosenCounters keyword = MkChosenCounters
  { kind :: CounterKind.CounterKind keyword,
    whichPermanent :: Filter.Filter keyword
  }
  deriving (Eq, Ord, Show)
