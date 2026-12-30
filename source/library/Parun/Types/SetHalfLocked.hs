{-# LANGUAGE Safe #-}

module Parun.Types.SetHalfLocked where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 709.5f / CR 709.5g: lock or unlock halves of each permanent the ref
-- names, each half chosen while the effect is applied (CR 608.2d,
-- Parun.Types.Prompt.ChooseHalf).
data SetHalfLocked = MkSetHalfLocked
  { -- | Every eligible half, with no prompt; else one. The only route to CR 709.5i's gaining both.
    every :: Bool,
    -- | The state the half ends in: True is locked (CR 709.5g), False unlocked (CR 709.5f).
    locked :: Bool,
    -- | The permanents: a target, or a choice an earlier instruction bound.
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
