{-# LANGUAGE Safe #-}

module Parun.Types.LifePerCounter where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind

-- | This much life for each counter of one kind on the permanent the cost is on (Tornado).
data LifePerCounter keyword = MkLifePerCounter
  { life :: Natural.Natural,
    kind :: CounterKind.CounterKind keyword
  }
  deriving (Eq, Ord, Show)
