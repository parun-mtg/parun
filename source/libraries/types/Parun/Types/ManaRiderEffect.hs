{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ManaRiderEffect where

import qualified Data.Data as Data
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 106.6's second shape, reduced to its payload: WHAT a mana-producing
-- effect does to the spell or ability its mana is spent on, once the rider's
-- condition (Parun.Types.ManaRider) has matched.
--
-- A CLASSIFICATION and not an effect. Parun.Types.Effect is the open half's
-- vocabulary and grows forever; this type is the closed half's, and every arm
-- names a question some rule in the rulebook already asks -- which is what lets
-- Parun.Engine.Event ask it without learning what a card says. Nothing here may
-- ever mean "run these effects": that shape is CR 603.7a's delayed triggered
-- ability, the third of rule 106.6's shapes, and it carries a whole ability
-- rather than a word (Parun.Types.WhenSpent).
--
-- The interpreter is Parun.Engine.ManaRider, which is where the casing lives so
-- that Parun.Engine.Event.counterOne can ask one typed question --
-- Parun.Engine.PlayerEffect.cantBeCountered's arrangement, and for its reason.
--
-- An arm is answered on one of two roads, and which one is a property of the
-- payload rather than a choice: a payload nothing but the rule asking it can
-- observe is read back off CR 400.7d's record when that rule asks
-- (Parun.Engine.ManaRider.uncounterable), and one with an independently
-- observable existence is MINTED at payment (Parun.Engine.ManaRider.granted),
-- which is CR 106.6a's "a separate effect is created once for each mana
-- produced".
data ManaRiderEffect
  = -- | CR 701.6a, denied through CR 101.2: the spell the mana paid for can't
    -- be countered. Boseiju, Who Shelters All's "if that mana is spent on an
    -- instant or sorcery spell, that spell can't be countered" and Delighted
    -- Halfling's "and that spell can't be countered" are the printings.
    --
    -- NOT Parun.Types.Counterability, which is CR 113.6g -- an object's OWN
    -- ability about itself, a field of its face that nothing writes at runtime.
    -- NOT Parun.Types.PlayerEffect.CantBeCountered either, which is CR 613.11's
    -- rules modification (Prowling Serpopard), a stored row a resolution
    -- installs; it names one spell only through a slot a later cast binds
    -- (Savage Summoning), and no resolution installs a row here.
    CantBeCountered
  | -- | CR 611.2: the spell the mana paid for gains this keyword for this
    -- duration. Generator Servant's "it gains haste until end of turn" and
    -- Domri, Chaos Bringer's "it gains riot" (Duration.Indefinite) are the
    -- printings.
    --
    -- The grant rides CR 400.7a onto the permanent the spell becomes
    -- (Parun.Engine.Event.carryOver), which is what makes it observable at all --
    -- a haste on a spell is nothing.
    GainsKeyword Keyword.Keyword Duration.Duration
  | -- | CR 614.1d: the permanent the spell the mana paid for becomes enters
    -- with these additional counters. Guildmages' Forum's "that creature
    -- enters with an additional +1/+1 counter on it" is the printing.
    EntersWithCounters WithCounters.WithCounters
  deriving (Data.Data, Eq, Ord, Show)
