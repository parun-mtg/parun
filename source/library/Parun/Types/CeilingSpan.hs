{-# LANGUAGE Safe #-}

module Parun.Types.CeilingSpan where

-- | What one source's damage at one time shares a
-- Parun.Types.DamageRewrite.PreventUpTo ceiling across (CR 615.10, 702.64b).
data CeilingSpan
  = -- | Each recipient has its own ceiling.
    EachRecipient
  | -- | One ceiling over every recipient, divided by the shielded side (Cover of Winter's rulings).
    AcrossRecipients
  deriving (Bounded, Enum, Eq, Ord, Show)
