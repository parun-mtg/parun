{-# LANGUAGE Safe #-}

module Parun.Types.Regenerability where

-- | CR 701.19c: whether a would-be-destroyed event admits a regeneration
-- shield. A property of the DESTRUCTION, not of the permanent: a lasting
-- prohibition (Parun.Types.ActiveObjectProhibition) is converted into this
-- value as the event is proposed.
--
-- An unapplied shield is never consumed. Gates regeneration ONLY: another
-- destruction replacement (CR 702.89a) must still apply.
data Regenerability
  = Regenerable
  | CantBeRegenerated
  deriving (Bounded, Enum, Eq, Ord, Show)
