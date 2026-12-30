{-# LANGUAGE Safe #-}

module Parun.Types.RollModifier where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.RerollReach as RerollReach

-- | CR 706.2b: HOW a modifier reaching a die roll from outside the roll's own
-- instruction changes the natural result, sorted into the two steps that rule
-- takes in order.
data RollModifier
  = -- | CR 706.2b's FIRST step: reroll as many of the dice as it reaches, the
    -- old number still rolled
    -- (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md), not
    -- ignored (CR 706.6).
    Reroll RerollReach.RerollReach
  | -- | CR 706.2b's SECOND step: move the result by this much, the direction chosen as applied.
    IncreaseOrDecrease Natural.Natural
  deriving (Eq, Ord, Show)
