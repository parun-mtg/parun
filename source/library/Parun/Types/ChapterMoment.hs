{-# LANGUAGE Safe #-}

module Parun.Types.ChapterMoment where

-- | Which moment of a Saga's final chapter ability a Parun.Types.WatchedAbility
-- watcher fires at.
data ChapterMoment
  = -- | CR 603.3b: it triggers.
    Triggers
  | -- | CR 608.2n: it finishes resolving and leaves the stack.
    Resolves
  deriving (Bounded, Enum, Eq, Ord, Show)
