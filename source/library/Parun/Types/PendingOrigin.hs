{-# LANGUAGE Safe #-}

module Parun.Types.PendingOrigin where

-- | Which kind of replacement queued a Parun.Types.PendingReplacementEffect,
-- for what its drain does besides, or in place of, running the effects.
data PendingOrigin
  = -- | Every queuer the three below are not; the drain only runs the effects.
    Ordinary
  | -- | CR 400.7 / 614.6: a ZoneChangeR rider; the drain binds what the Binding.departedPermanent target arrived as under Binding.became (Ravenloft Adventurer).
    ZoneChangeRider
  | -- | CR 701.27f / 701.27i: an "as this transforms" row; the drain samples the transform's event again after it (Olag, Ludevic's Hubris).
    AsTransforms
  | -- | CR 702.89a: umbra armor's "destroy this Aura"; the drain destroys the row's source as the replaced destruction's cause, none for a rule's (Hyena Umbra's ruling of 2024-06-07).
    UmbraArmor
  deriving (Bounded, Enum, Eq, Ord, Show)
