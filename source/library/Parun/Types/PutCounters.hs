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
-- permanent, so a division's part (Quantity.Share) is each one's own
-- (CR 608.2d).
--
-- Each named permanent is its own event for CR 616.1, whatever the kinds put on
-- it.
--
-- `totalAtMost` caps the settled placement, after CR 616.1's loop (CR 101.2,
-- CR 609.3; clockwork-beast-stops-at-seven-under-doubling-season).
--
-- `slot` binds the permanents ACTUALLY given a counter, so not one whose
-- placement CR 614 replaced down to none or CR 101.2 forbade, and nothing when
-- nothing was placed. It also carries the number settled in all, read as
-- Quantity.InSlot, and each permanent's own, read as Quantity.Share.
data PutCounters = MkPutCounters
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    -- | CR 608.2d: kinds offered beside `kind`, one chosen per permanent before any is placed.
    alternatives :: [CounterKind.CounterKind Keyword.Keyword],
    quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef,
    totalAtMost :: Maybe Natural.Natural,
    slot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the player putting the counters; Nothing is the resolution's controller.
    putter :: Maybe PlayerRef.PlayerRef,
    -- | CR 608.2f: the rest of this one instruction's placements, made in the same action.
    --
    -- Unprinted: a total limit or a slot beside further placements, which
    -- Parun.Codec.PutCounters refuses.
    also :: [PutCountersPart.PutCountersPart]
  }
  deriving (Eq, Ord, Show)

-- | Every placement the instruction makes, its own first.
parts :: PutCounters -> NonEmpty.NonEmpty PutCountersPart.PutCountersPart
parts put = PutCountersPart.MkPutCountersPart (kind put) (alternatives put) (quantity put) (ref put) NonEmpty.:| also put
