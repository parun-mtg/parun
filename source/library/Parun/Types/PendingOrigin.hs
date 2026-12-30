{-# LANGUAGE Safe #-}

module Parun.Types.PendingOrigin where

-- | Which kind of replacement queued a Parun.Types.PendingReplacementEffect,
-- for what its drain does besides, or in place of, running the effects.
data PendingOrigin
  = -- | Every queuer the three below are not; the drain only runs the effects.
    Ordinary
  | -- | CR 400.7 / 614.6: a ZoneChangeR rider; Binding.became is what departedPermanent arrived as.
    ZoneChangeRider
  | -- | CR 701.27f / 701.27i: an "as this transforms" row; the drain resamples that event after it.
    AsTransforms
  | -- | CR 702.89a: umbra armor; the drain destroys its source under the replaced event's cause.
    UmbraArmor
  deriving (Bounded, Enum, Eq, Ord, Show)
