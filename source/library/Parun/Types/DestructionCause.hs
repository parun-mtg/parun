{-# LANGUAGE Safe #-}

module Parun.Types.DestructionCause where

-- | CR 122.1c: whether an EFFECT is what destroys the permanent. Nothing about
-- a proposed destruction says so, so the caller carries it in.
--
-- It decides which candidates are OFFERED the event
-- (Parun.Engine.Replacement.admits), so one the cause refuses is never
-- consumed.
data DestructionCause
  = -- | A resolving spell or ability's effect (CR 609.1) -- Doom Blade's
    -- "destroy target creature", which is Parun.Engine.Event.Destruction.destroy and
    -- destroyReturning.
    ByEffect
  | -- | A rule, acting on its own: CR 704.5g's lethal damage and CR 704.5h's
    -- deathtouch damage, the only destructions the rules perform without an
    -- effect, both raised by Parun.Engine.Sba through
    -- Parun.Engine.Event.Destruction.destructionsStanding, and a destruction replacing one
    -- of them (Parun.Engine.Event.Caused.asPartOf). CR 122.1c's replacement does not reach
    -- these; CR 701.19a's regeneration and CR 702.89a's umbra armor do, which is
    -- why the arms of Parun.Types.DestructionRewrite read this differently.
    ByRule
  deriving (Bounded, Enum, Eq, Ord, Show)
