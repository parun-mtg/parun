{-# LANGUAGE Safe #-}

module Parun.Types.SpecializeCondition where

import qualified Numeric.Natural as Natural

-- | The "activate only if" printed after "Specialize [cost]" (CR 602.5b).
--
-- Not a Parun.Types.Condition, which names Keyword and would close a module
-- cycle; Parun.Engine.Keyword.specialize says each as one.
data SpecializeCondition
  = -- | "If a player has N or less life" (CR 119).
    LifeAtMost Natural.Natural
  | -- | "If you control N or more lands".
    LandsAtLeast Natural.Natural
  deriving (Eq, Ord, Show)
