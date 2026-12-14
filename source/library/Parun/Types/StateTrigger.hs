{-# LANGUAGE Safe #-}

module Parun.Types.StateTrigger where

import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Condition as Condition

-- | CR 603.8: a state trigger -- the objects it watches, and the condition
-- each is judged by.
data StateTrigger = MkStateTrigger
  { -- | The bearer itself ("when this artifact has twenty or more charge
    -- counters on it"), or each battlefield permanent the Filter admits
    -- ("whenever a creature has four or more fuse counters on it"), bound
    -- under Binding.became when it triggers.
    subject :: ActingPermanent.ActingPermanent,
    -- | The state, evaluated against the watched object with the ability's
    -- source as its context.
    condition :: Condition.Condition
  }
  deriving (Eq, Ord, Show)

-- | "When this ... ": the bearer judged by the condition. The codec's default
-- subject.
ofSelf :: Condition.Condition -> StateTrigger
ofSelf = MkStateTrigger ActingPermanent.Self
