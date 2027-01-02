{-# LANGUAGE Safe #-}

module Parun.Types.RollModifier where

import qualified Parun.Types.RerollReach as RerollReach
import qualified Parun.Types.RollShift as RollShift
import qualified Parun.Types.SwapSource as SwapSource

-- | CR 706.2b: HOW a modifier reaching a die roll from outside the roll's own
-- instruction changes the natural result, sorted into the two steps that rule
-- takes in order.
data RollModifier
  = -- | CR 706.2b's FIRST step: reroll as many of the dice as it reaches, the
    -- old number still rolled
    -- (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md), not
    -- ignored (CR 706.6).
    Reroll RerollReach.RerollReach
  | -- | CR 706.2b's SECOND step: move one die's result, the way chosen as applied.
    Shift RollShift.RollShift
  | -- | CR 706.2: put another number in place of one die's result, among the second step's
    -- (docs/decisions/when-a-result-is-exchanged-or-replaced-by-a-stored-one.md).
    Swap SwapSource.SwapSource
  deriving (Eq, Ord, Show)
