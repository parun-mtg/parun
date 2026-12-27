{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutPass where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ShortcutStep as ShortcutStep

-- | CR 733.2a: a pass of a loop its player may propose to repeat, or every
-- player passing in turn, which may be done once.
data ShortcutPass = MkShortcutPass
  { steps :: NonEmpty.NonEmpty ShortcutStep.ShortcutStep,
    -- | The most times one proposal may repeat it.
    most :: Natural.Natural,
    -- | Whether it was tried, and stops repeating there; of players passing,
    -- whether that stops with something still on the stack.
    exhausted :: Bool
  }
  deriving (Eq, Ord, Show)
