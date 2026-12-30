{-# LANGUAGE Safe #-}

module Parun.Types.SlotCount where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TargetCount as TargetCount

-- | CR 601.2c: how many targets one instance of the word "target" takes, as the
-- card states it. `at` turns it into a range of numbers once CR 601.2b has
-- announced X.
data SlotCount
  = -- | CR 601.2c: the range the card prints.
    Printed TargetCount.TargetCount
  | -- | CR 601.2b / CR 601.2c: exactly the announced X.
    AnnouncedX
  | -- | CR 601.2b / CR 601.2c: zero through the announced X.
    UpToAnnouncedX
  | -- | CR 601.2c: a number the board computes, exactly or as a ceiling; no ceiling is any number.
    Computed HowMany.HowMany
  deriving (Eq, Ord, Show)

-- | CR 601.2b / CR 601.2c: the range once the value of X is known.
--
-- Pass zero where no X was announced: a triggered ability announces none of its
-- own, and only a rule gives it one (CR 107.3m, 702.37f, 702.168e, 107.3e). A
-- castability gate asked before the announcement reads
-- Parun.Engine.Target.countAt instead.
--
-- `evaluate` answers the computed arm, zero for a number the board cannot
-- supply. An exact computed count may read CR 601.2b's announcements (Comet
-- Storm's kicks), so call this after them.
at :: (Quantity.Quantity -> Natural.Natural) -> Natural.Natural -> SlotCount -> TargetCount.TargetCount
at evaluate x c = case c of
  Printed count -> count
  AnnouncedX -> TargetCount.MkTargetCount {TargetCount.least = x, TargetCount.most = Just x}
  UpToAnnouncedX -> TargetCount.upTo x
  Computed (HowMany.Exactly q) -> let n = evaluate q in TargetCount.MkTargetCount {TargetCount.least = n, TargetCount.most = Just n}
  Computed (HowMany.UpTo q) -> maybe TargetCount.anyNumber (TargetCount.upTo . evaluate) q

-- | May this slot be answered with more than one target? True for any count X
-- or the board sets, which nothing bounds at one.
plural :: SlotCount -> Bool
plural c = case c of
  Printed count -> TargetCount.plural count
  AnnouncedX -> True
  UpToAnnouncedX -> True
  Computed _ -> True

-- | The Quantity this count reads, where it reads one. A walk over a slot's
-- numbers needs this beside TargetSlot.amount.
quantity :: SlotCount -> Maybe Quantity.Quantity
quantity c = case c of
  Printed _ -> Nothing
  AnnouncedX -> Nothing
  UpToAnnouncedX -> Nothing
  Computed count -> HowMany.quantity count

-- | `quantity`'s write side; a count that reads none is left alone.
mapQuantity :: (Quantity.Quantity -> Quantity.Quantity) -> SlotCount -> SlotCount
mapQuantity f c = case c of
  Printed count -> Printed count
  AnnouncedX -> AnnouncedX
  UpToAnnouncedX -> UpToAnnouncedX
  Computed (HowMany.Exactly q) -> Computed (HowMany.Exactly (f q))
  Computed (HowMany.UpTo q) -> Computed (HowMany.UpTo (fmap f q))
