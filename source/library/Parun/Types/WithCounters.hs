{-# LANGUAGE Safe #-}

module Parun.Types.WithCounters where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 614.1c's as-enters rewrite: which counters the permanent enters with,
-- and how many of each.
--
-- A MAP BY KIND, because a permanent's own text can name several kinds at once
-- (Agent's Toolkit, #2314). One row per kind would make each its own candidate
-- in CR 616.1's pool, offering an ordering the card does not have, where CR
-- 614.5 gives a scaling replacement ONE opportunity across the whole entry.
--
-- The EMPTY map is representable in the type and unsayable on the wire:
-- Parun.Codec.WithCounters decodes through Common.nonEmptyKeyedList.
newtype WithCounters = MkWithCounters
  { counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity
  }
  deriving (Eq, Ord, Show)

-- | The one-kind row every keyword and every intrinsic ability mints: vanishing's
-- time counters (CR 702.63a), fading's fade counters (CR 702.32a), modular's
-- +1/+1 counters (CR 702.43a), a Saga's lore counter (CR 715.3a), a
-- planeswalker's loyalty (CR 306.5b) and a battle's defense (CR 310.4b).
one :: CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity -> WithCounters
one kind amount = MkWithCounters (Map.singleton kind amount)
