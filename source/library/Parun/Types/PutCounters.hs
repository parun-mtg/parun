{-# LANGUAGE Safe #-}

module Parun.Types.PutCounters where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PutCounters arm. `quantity` is read per
-- permanent, so a division's part (Quantity.Share) is each one's own:
-- "distribute three stun counters" is an Effect.Divide and then this (CR
-- 608.2d).
--
-- ONE kind per placement, a second kind being a second placement in `also`;
-- `alternatives` lets the controller choose that kind per permanent instead. A
-- card's "each kind of counter" (Vorel of the Hull Clade) is
-- Parun.Types.PutCountersFrom from a permanent onto itself, and one counter of
-- each kind among a group (Exotic Pets) is Parun.Types.PutCounterOfEachKind.
--
-- Each named permanent is its own event for CR 616.1, whatever the kinds put on
-- it (Event.putCountersTogether): a Hardened Scales seeing three creatures gets
-- three opportunities, not one.
--
-- `totalAtMost` is Clockwork Beast's "this ability can't cause the total number
-- of +1/+0 counters on this creature to be greater than seven", asked of the
-- settled placement after CR 616.1's loop (CR 101.2, CR 609.3). The scenario
-- clockwork-beast-stops-at-seven-under-doubling-season proves it.
--
-- `slot` binds as a group the permanents this instruction ACTUALLY put a
-- counter on, so a placement CR 614 replaced down to none or CR 101.2 forbade
-- does not count; nothing is bound when nothing was placed. The same slot
-- carries the number of counters settled in all, read as Quantity.InSlot, and
-- each permanent's own count as its division, read as Quantity.Share.
data PutCounters = MkPutCounters
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    -- | CR 608.2d: kinds offered beside `kind`, the controller choosing one
    -- for each permanent before any counter is placed (Invoke the Ancients);
    -- empty for one fixed kind.
    alternatives :: [CounterKind.CounterKind Keyword.Keyword],
    quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef,
    totalAtMost :: Maybe Natural.Natural,
    slot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the player the instruction names as putting the
    -- counters, "target player puts" (Shadrix Silverquill); Nothing is the
    -- resolution's controller.
    putter :: Maybe PlayerRef.PlayerRef,
    -- | CR 608.2f: the rest of the placements this one instruction makes, in
    -- the same action: Unexpected Fangs' "a +1/+1 counter and a lifelink
    -- counter". A later instruction ("then double the number", Growth Curve) is
    -- its own PutCounters.
    --
    -- Unprinted: a total limit or a slot beside further placements, which
    -- Parun.Codec.PutCounters refuses.
    also :: [PutCountersPart.PutCountersPart]
  }
  deriving (Eq, Ord, Show)

-- | Every placement the instruction makes, its own first.
parts :: PutCounters -> NonEmpty.NonEmpty PutCountersPart.PutCountersPart
parts put = PutCountersPart.MkPutCountersPart (kind put) (alternatives put) (quantity put) (ref put) NonEmpty.:| also put
