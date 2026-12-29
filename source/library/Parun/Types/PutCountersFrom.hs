{-# LANGUAGE Safe #-}

module Parun.Types.PutCountersFrom where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PutCountersFrom arm (CR 122.8). NO
-- QUANTITY: rule 122.8 names no count, so what crosses is a per-kind tally.
-- `kind` is Nothing for every kind the first object had (Iron Apprentice) and
-- Just for that kind's tally alone (Selfless Police Captain).
--
-- `from` and `ref` naming the SAME permanent is CR 701.10e's "double the number
-- of each kind of counter" (Vorel of the Hull Clade), all in one placement.
-- Under an Effect.ForEach over a target slot it is Deepglow Skate's "on any
-- number of target permanents", each its own tally.
--
-- One kind and not a set, though the rule says "kind(s)": no printing names two
-- (Scryfall @oracle:\/put (its|those)[^.]*counters on\/@ with
-- @unique=cards&include_extras=true@, 2026-08-31).
--
-- NOT Parun.Types.MoveCounters, though the printed text reads like one: the
-- counters ceased to exist when the object left the battlefield (CR 122.2), so
-- there is nothing left to remove, and rule 122.8 says the player doesn't move
-- them.
--
-- `from` may instead be Parun.Engine.Binding's reserved thoseKinds slot, whose
-- tally is what the trigger's own event put (CR 122.6) rather than all an
-- object has: Captain Marvel, Apex Avenger's "the same number and kind of
-- counters".
data PutCountersFrom = MkPutCountersFrom
  { from :: SlotName.SlotName,
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    ref :: ObjectRef.ObjectRef,
    -- | CR 608.2c: who puts them, Parun.Types.PutCounters' putter: Bold
    -- Plagiarist's "they put"; Nothing is the resolution's controller.
    putter :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
