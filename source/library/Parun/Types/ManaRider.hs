{-# LANGUAGE Safe #-}

module Parun.Types.ManaRider where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect

-- | CR 106.6's second shape: a mana-producing spell or ability that has "an
-- additional effect that affects the spell or ability that mana is spent on".
--
-- Beside Parun.Types.ManaRestriction rather than a field of it, because the
-- printings take them separately (Boseiju, Who Shelters All a rider alone,
-- Mishra's Workshop a restriction alone, Delighted Halfling both), and a
-- restriction is a VETO where a rider narrows nothing.
--
-- The condition is the printed "if that mana is spent on ..." clause, evaluated
-- against the object being paid for (Parun.Engine.Mana.admitsUnder). ONE filter
-- and not the restriction's two halves, every printing saying "that spell";
-- Delighted Halfling's narrows nothing, which is the trivial @And []@.
--
-- Rides Parun.Types.ManaAddition and is copied onto every unit that instruction
-- adds (Parun.Types.ManaUnit, CR 106.6a).
data ManaRider = MkManaRider
  { -- | Which objects the rider is about. CR 106.6 says an additional effect
    -- "affects the spell or ability that mana is spent on", and this narrows
    -- WHICH such objects the printing means.
    condition :: Filter.Filter Keyword.Keyword,
    -- | What it does to one. A closed classification
    -- (Parun.Types.ManaRiderEffect), never a Parun.Types.Effect.
    effect :: ManaRiderEffect.ManaRiderEffect
  }
  deriving (Eq, Ord, Show)
