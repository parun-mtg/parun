{-# LANGUAGE Safe #-}

module Parun.Types.DestructionCause where

-- | CR 122.1c: whether an effect is what destroys the permanent, which the
-- proposed destruction does not say and the caller must.
--
-- It decides which candidates are offered the event
-- (Parun.Engine.Replacement.admits), so one the cause refuses is never
-- consumed.
data DestructionCause
  = -- | A resolving spell or ability's effect (CR 609.1).
    ByEffect
  | -- | A rule acting on its own: CR 704.5g or 704.5h, or a destruction replacing one of those.
    ByRule
  deriving (Bounded, Enum, Eq, Ord, Show)
