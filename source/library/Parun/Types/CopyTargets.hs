{-# LANGUAGE Safe #-}

module Parun.Types.CopyTargets where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | Where a copy put onto the stack by Parun.Types.Effect's CopyStackObject arm
-- gets its targets, by CR 707.10's answers. At most one can hold (see #2209).
data CopyTargets
  = -- | CR 707.10 alone: the copy keeps the decisions the original made,
    -- targets included.
    Copied
  | -- | CR 707.10c: "you may choose new targets for the copy" (Twincast).
    ChosenByController
  | -- | CR 707.10d: one copy per player or object this ref names that the
    -- original could target, other than what it already targets (Zada, Hedron
    -- Grinder; Radiate).
    ForEach ObjectRef.ObjectRef
  | -- | CR 707.10e: ONE copy, whose every target is the one player or object
    -- this ref names (Ivy, Gleeful Spellthief).
    Stated ObjectRef.ObjectRef
  deriving (Eq, Ord, Show)

-- | What a card copying with the original's targets writes, and the value the
-- codec elides.
defaultValue :: CopyTargets
defaultValue = Copied
