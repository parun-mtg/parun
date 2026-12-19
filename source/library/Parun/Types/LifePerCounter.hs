{-# LANGUAGE Safe #-}

module Parun.Types.LifePerCounter where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind

-- | The payload of Parun.Types.ComputedLife's PerCounterOnThis arm: this much
-- life for each counter of one kind on the permanent the cost is on (Tornado's
-- "Pay 3 life for each velocity counter on this enchantment").
--
-- PARAMETRIC in the keyword for the CounterKind it carries, exactly as
-- Parun.Types.CostComponent is.
data LifePerCounter keyword = MkLifePerCounter
  { life :: Natural.Natural,
    kind :: CounterKind.CounterKind keyword
  }
  deriving (Eq, Ord, Show)
