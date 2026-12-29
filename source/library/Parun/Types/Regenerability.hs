{-# LANGUAGE Safe #-}

module Parun.Types.Regenerability where

-- | CR 701.19c: whether a would-be-destroyed event admits a regeneration
-- shield. A property of the DESTRUCTION, not of the permanent. That rule's
-- LASTING prohibition (Hurr Jackal) is a stored continuous effect
-- (Parun.Types.ActiveObjectProhibition) that
-- Parun.Engine.Event.Destruction.resolveDestruction converts into this value
-- as it proposes the event.
--
-- CR 701.19c does NOT stop a shield being created, only being APPLIED, so an
-- unapplied shield is never consumed.
--
-- Gates regeneration ONLY: a destruction replacement that is not one, CR
-- 702.89a's umbra armor, must still apply, so the gate reads the
-- DestructionRewrite rather than suppressing the whole DestructionR class.
data Regenerability
  = Regenerable
  | CantBeRegenerated
  deriving (Bounded, Enum, Eq, Ord, Show)
