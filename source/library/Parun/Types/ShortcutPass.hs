{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutPass where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.StepBegan as StepBegan

-- | CR 733.2a: a pass of a loop its player may propose to repeat, or every
-- player passing in turn, which may be done once.
data ShortcutPass = MkShortcutPass
  { steps :: NonEmpty.NonEmpty ShortcutStep.ShortcutStep,
    -- | The later step that players passing end in, if any, and whose turn.
    upTo :: Maybe StepBegan.StepBegan,
    -- | The most times one proposal may repeat it.
    most :: Natural.Natural,
    -- | Whether it was tried, and stops repeating there; of players passing,
    -- whether it ends because they can pass no further, with something still
    -- on the stack or after a later step has begun.
    exhausted :: Bool
  }
  deriving (Eq, Ord, Show)
