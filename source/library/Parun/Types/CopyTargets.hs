{-# LANGUAGE Safe #-}

module Parun.Types.CopyTargets where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | Where a copy put onto the stack by Parun.Types.Effect's CopyStackObject arm
-- gets its targets (CR 707.10).
data CopyTargets
  = -- | CR 707.10 alone: the copy keeps the original's decisions, targets included.
    Copied
  | -- | CR 707.10c: "you may choose new targets for the copy" (Twincast).
    ChosenByController
  | -- | CR 707.10d: a copy per player or object named that it could target and doesn't already.
    ForEach ObjectRef.ObjectRef
  | -- | CR 707.10e: one copy, whose every target is the one player or object this ref names.
    Stated ObjectRef.ObjectRef
  deriving (Eq, Ord, Show)

-- | The original's targets, the value the codec elides.
defaultValue :: CopyTargets
defaultValue = Copied
