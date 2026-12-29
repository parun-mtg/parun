{-# LANGUAGE Safe #-}

module Parun.Types.ManaRiderEffect where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 106.6's second shape, reduced to its payload: WHAT a mana-producing
-- effect does to the spell or ability its mana is spent on, once the rider's
-- condition (Parun.Types.ManaRider) has matched.
--
-- A CLASSIFICATION and not an effect: every arm names a question some rule
-- already asks, so Parun.Engine.Event.Core can ask it without learning what a
-- card says. Nothing here may ever mean "run these effects", which is rule
-- 106.6's third shape (Parun.Types.WhenSpent).
--
-- The interpreter is Parun.Engine.ManaRider. A payload nothing but the rule
-- asking it can observe is read back off CR 400.7d's record when that rule asks
-- (`uncounterable`), and one with an independently observable existence is
-- MINTED at payment (`granted`), CR 106.6a's "a separate effect is created once
-- for each mana produced".
data ManaRiderEffect
  = -- | CR 701.6a, denied through CR 101.2: the spell the mana paid for can't
    -- be countered (Boseiju, Who Shelters All; Delighted Halfling).
    --
    -- NOT Parun.Types.Counterability, which is CR 113.6g, an object's OWN
    -- ability about itself. NOT Parun.Types.PlayerEffect.CantBeCountered
    -- either, which is CR 613.11's rules modification, a stored row a
    -- resolution installs.
    CantBeCountered
  | -- | CR 611.2: the spell the mana paid for gains this keyword for this
    -- duration (Generator Servant, Domri, Chaos Bringer). The grant rides CR
    -- 400.7a onto the permanent the spell becomes
    -- (Parun.Engine.Event.Carry.carryOver).
    GainsKeyword Keyword.Keyword Duration.Duration
  | -- | CR 614.1d: the permanent the spell the mana paid for becomes enters
    -- with these additional counters. Guildmages' Forum's "that creature
    -- enters with an additional +1/+1 counter on it" is the printing.
    EntersWithCounters WithCounters.WithCounters
  deriving (Eq, Ord, Show)
