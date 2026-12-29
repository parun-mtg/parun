{-# LANGUAGE Safe #-}

module Parun.Types.StackObjectKind where

-- | Which of CR 601.2c's announcement roads put an object on the stack: a spell
-- (CR 112.1), an activated ability (CR 113.3b, 602.2b), or a triggered ability
-- (CR 113.3c, 603.3d).
--
-- Recorded on Parun.Types.BecameTarget rather than re-derived:
-- Parun.Engine.Event's matcher has no GameState, and the targeting object can
-- leave the stack before anything reads the event.
--
-- Not a Bool: @Spell@ says which limb of the rule is in play.
data StackObjectKind
  = -- | CR 112.1: "A spell is a card on the stack." Parun.Engine.Cast's
    -- announcement.
    Spell
  | -- | CR 113.3b's activated ability -- Parun.Engine.Activate's announcement.
    ActivatedAbility
  | -- | CR 113.3c's triggered ability -- Parun.Engine.Engine's announcement.
    TriggeredAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
