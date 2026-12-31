{-# LANGUAGE Safe #-}

module Parun.Types.CeilingSpan where

-- | What damage dealt at one time shares a Parun.Types.DamageRewrite.PreventUpTo
-- ceiling (CR 615.10, 702.64b).
data CeilingSpan
  = -- | Each source has its own ceiling for each recipient.
    EachRecipient
  | -- | One ceiling for each source over every recipient, divided by the shielded side (Cover of Winter's rulings).
    AcrossRecipients
  | -- | One ceiling for each recipient over every source, divided by the shielded side (CR 700.1).
    --
    -- (docs/decisions/whether-a-ceiling-on-damage-dealt-at-one-time-is-one-for-every-source.md)
    AcrossSources
  deriving (Bounded, Enum, Eq, Ord, Show)
