{-# LANGUAGE Safe #-}

module Parun.Types.CounterKindFamily where

-- | WHICH KIND a Parun.Types.CounterKind is, with its payload dropped. One
-- constructor for every 'Parun.Types.CounterKind' constructor, nullary ones
-- included.
--
-- CR 122.1 makes counters with the same name interchangeable, so
-- Parun.Codec.CounterName must reject the spelling of every kind below, and
-- that set has to be COMPLETE. Bounded and Enum here enumerate it;
-- 'Parun.Types.CounterKind' cannot derive them, two arms carrying payloads.
-- Parun.Codec.CounterName.familyOf takes no wildcard, so a new kind must pass
-- through a constructor here.
--
-- It imports NOTHING: 'Parun.Types.CounterKind' names Parun.Types.CounterName,
-- so naming the kind back would close a cycle. No codec: nothing puts a family
-- on the wire.
data CounterKindFamily
  = -- | CR 122.1a: Parun.Types.CounterKind.PlusOnePlusOne.
    PlusOnePlusOne
  | -- | CR 122.1a: Parun.Types.CounterKind.MinusOneMinusOne.
    MinusOneMinusOne
  | -- | CR 122.1b: Parun.Types.CounterKind.Keyword, whichever keyword it carries.
    -- The payload is dropped exactly as Parun.Types.KeywordFamily drops toxic's N.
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
  | -- | CR 122.1a: Parun.Types.CounterKind.UnsafePowerToughness, whatever its
    -- numbers.
    PowerToughness
  | -- | CR 122.1: Parun.Types.CounterKind.Named, whichever name it carries. The
    -- open arm, and with PowerToughness one of the two that reserve no
    -- spelling -- the names it carries are what the reserved set is checked
    -- AGAINST.
    Named
  deriving (Bounded, Enum, Eq, Ord, Show)
