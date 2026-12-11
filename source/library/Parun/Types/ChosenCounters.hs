{-# LANGUAGE Safe #-}

module Parun.Types.ChosenCounters where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter

-- | Parun.Types.BlightCost's plain form: the counters, of this kind, go on one
-- permanent the Filter admits, chosen by the payer (CR 118.1). Hatchet Bully's
-- "Put a -1\/-1 counter on a creature you control" and Sheltering Ancient's
-- "Put a +1\/+1 counter on a creature an opponent controls" are printings.
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.CostComponent is.
data ChosenCounters keyword = MkChosenCounters
  { kind :: CounterKind.CounterKind keyword,
    whichPermanent :: Filter.Filter keyword
  }
  deriving (Eq, Ord, Show)
