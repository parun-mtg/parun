{-# LANGUAGE Safe #-}

module Parun.Types.Copyability where

-- | Whether a spell or an ability can be copied (CR 707.10, CR 113.6g):
-- SELF-referential, functioning on the stack, with no layer to fold through.
-- A field of its own beside Parun.Types.Counterability, whose conditional
-- form and foreign carriers copying has no producer for.
data Copyability
  = -- | CR 707.10: an effect may copy the spell or ability.
    Copyable
  | -- | CR 113.6g: an effect that would copy the spell or ability creates no copy.
    CantBeCopied
  deriving (Bounded, Enum, Eq, Ord, Show)
