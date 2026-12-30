{-# LANGUAGE Safe #-}

module Parun.Types.StackObjectKind where

-- | Which of CR 601.2c's announcement roads put an object on the stack.
-- Recorded on Parun.Types.BecameTarget, since the targeting object can leave
-- the stack before anything reads the event.
data StackObjectKind
  = -- | CR 112.1: a spell.
    Spell
  | -- | CR 113.3b: an activated ability.
    ActivatedAbility
  | -- | CR 113.3c: a triggered ability.
    TriggeredAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
