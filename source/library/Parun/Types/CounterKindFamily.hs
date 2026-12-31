{-# LANGUAGE Safe #-}

module Parun.Types.CounterKindFamily where

-- | Which kind a Parun.Types.CounterKind is, with its payload dropped: one
-- constructor for every 'Parun.Types.CounterKind' constructor.
--
-- Parun.Codec.CounterName must reject the spelling of every kind below
-- (CR 122.1), so the set has to be COMPLETE: Bounded and Enum enumerate it, and
-- that module's familyOf takes no wildcard.
data CounterKindFamily
  = -- | CR 122.1a: Parun.Types.CounterKind.PlusOnePlusOne.
    PlusOnePlusOne
  | -- | CR 122.1a: Parun.Types.CounterKind.MinusOneMinusOne.
    MinusOneMinusOne
  | -- | CR 122.1b: Parun.Types.CounterKind.Keyword, whichever keyword it carries.
    Keyword
  | -- | CR 122.1e: Parun.Types.CounterKind.Loyalty.
    Loyalty
  | -- | CR 715.3: Parun.Types.CounterKind.Lore.
    Lore
  | -- | CR 122.1g: Parun.Types.CounterKind.Defense.
    Defense
  | -- | CR 702.62a / 702.63a: Parun.Types.CounterKind.Time.
    Time
  | -- | CR 702.32a: Parun.Types.CounterKind.Fade.
    Fade
  | -- | CR 702.24a: Parun.Types.CounterKind.Age.
    Age
  | -- | CR 122.1c: Parun.Types.CounterKind.Shield.
    Shield
  | -- | CR 122.1h: Parun.Types.CounterKind.Finality.
    Finality
  | -- | CR 122.1d: Parun.Types.CounterKind.Stun.
    Stun
  | -- | CR 711.2: Parun.Types.CounterKind.Level.
    Level
  | -- | CR 122.1j: Parun.Types.CounterKind.Hone.
    Hone
  | -- | CR 613.4b: Parun.Types.CounterKind.BasePowerToughness, whatever its numbers.
    BasePowerToughness
  | -- | CR 122.1a: Parun.Types.CounterKind.UnsafePowerToughness, whatever its numbers.
    PowerToughness
  | -- | CR 122.1: Parun.Types.CounterKind.Named, whichever name it carries.
    --
    -- With PowerToughness and BasePowerToughness, one of the three that reserve no spelling.
    Named
  deriving (Bounded, Enum, Eq, Ord, Show)
