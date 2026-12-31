{-# LANGUAGE Safe #-}

module Parun.Types.ManaRiderEffect where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 106.6: what a rider does to the spell or ability its mana is spent on.
-- Each arm answers a question some rule asks; "run these effects" is
-- Parun.Types.WhenSpent.
data ManaRiderEffect
  = -- | CR 701.6a: the spell the mana paid for can't be countered (CR 101.2).
    CantBeCountered
  | -- | CR 611.2: the spell gains this keyword for this duration, its permanent too (CR 400.7a).
    GainsKeyword Keyword.Keyword Duration.Duration
  | -- | CR 611.2 / 613.4b: the spell has this base power and toughness, its permanent too.
    SetsBasePowerToughness SetBasePowerToughness.SetBasePowerToughness Duration.Duration
  | -- | CR 614.1d: the permanent the spell becomes enters with these additional counters.
    EntersWithCounters WithCounters.WithCounters
  deriving (Eq, Ord, Show)
