{-# LANGUAGE Safe #-}

module Parun.Types.RollModifier where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.RerollReach as RerollReach

-- | CR 706.2b: HOW a modifier reaching a die roll from outside the roll's own
-- instruction changes the natural result. The rule sorts every such modifier
-- into two buckets and considers them in that order, so this is the
-- classification that ordering reads. What the effect WATCHES is
-- Parun.Types.ModifiedRoll's.
data RollModifier
  = -- | CR 706.2b's FIRST step: throw the same die again and take the new
    -- number as the natural result, the old one still a roll that came up
    -- (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md), on as
    -- many of the roll's dice as it reaches. NOT CR 706.6's ignored roll: the
    -- first result happened and has already triggered abilities (CR 706.7).
    Reroll RerollReach.RerollReach
  | -- | CR 706.2b's SECOND step: increase or decrease the result by this amount,
    -- the direction chosen as the modifier is applied (Night Shift of the Living
    -- Dead's "increase or decrease the result by 1").
    IncreaseOrDecrease Natural.Natural
  deriving (Eq, Ord, Show)
