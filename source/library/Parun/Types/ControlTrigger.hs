{-# LANGUAGE Safe #-}

module Parun.Types.ControlTrigger where

import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject

-- | CR 603.2 / 603.10d over a control change: which way it moved relative to
-- "you", and which permanent changed hands.
data ControlTrigger = MkControlTrigger
  { direction :: ControlDirection.ControlDirection,
    subject :: ControlSubject.ControlSubject
  }
  deriving (Eq, Ord, Show)
