{-# LANGUAGE Safe #-}

module Parun.Types.SlotCount where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TargetCount as TargetCount

-- | CR 601.2c: how many targets one instance of the word "target" takes, as the
-- CARD states it. A Parun.Types.TargetCount is a range of NUMBERS, whose
-- readers all stand after CR 601.2b's announcement; `at` below is the one
-- crossing.
data SlotCount
  = -- | CR 601.2c: the range the card prints ("up to two target creatures").
    Printed TargetCount.TargetCount
  | -- | CR 601.2c with CR 601.2b: exactly the announced X ("each of X target
    -- creatures", Rot-Curse Rakshasa).
    AnnouncedX
  | -- | CR 601.2c with CR 601.2b: zero through the announced X ("up to X target
    -- artifacts and/or enchantments", Pest Infestation).
    UpToAnnouncedX
  | -- | CR 601.2c: a number the board computes, exactly ("choose another target
    -- for each time this spell was kicked", Comet Storm) or as a ceiling ("up
    -- to X target creatures ... where X is your devotion to black", Mogis's
    -- Marauder); an UpTo with no ceiling is Printed's "any number".
    Computed HowMany.HowMany
  deriving (Eq, Ord, Show)

-- | CR 601.2b then CR 601.2c: the range once the value of X is known.
-- AnnouncedX's collapses to a point, leaving nothing for CR 601.2c to ask;
-- UpToAnnouncedX's runs from zero to X.
--
-- Pass zero where no X has been announced. A TRIGGERED ability announces none
-- of its own, so a rule gives it one or it is zero (CR 107.3m, 702.37f,
-- 702.168e, 107.3e; Parun.Engine.Engine.placeBorne). A castability gate asked
-- before the announcement reads every count instead
-- (Parun.Engine.Target.countAt).
--
-- `evaluate` answers the computed arm, zero for a number the board cannot
-- supply. An exact computed count is read once CR 601.2b's announcements are
-- made (Comet Storm's kicks), so it too collapses to a point.
at :: (Quantity.Quantity -> Natural.Natural) -> Natural.Natural -> SlotCount -> TargetCount.TargetCount
at evaluate x c = case c of
  Printed count -> count
  AnnouncedX -> TargetCount.MkTargetCount {TargetCount.least = x, TargetCount.most = Just x}
  UpToAnnouncedX -> TargetCount.upTo x
  Computed (HowMany.Exactly q) -> let n = evaluate q in TargetCount.MkTargetCount {TargetCount.least = n, TargetCount.most = Just n}
  Computed (HowMany.UpTo q) -> maybe TargetCount.anyNumber (TargetCount.upTo . evaluate) q

-- | May this slot be answered with more than one target? True for either count
-- the announced X sets, which no card bounds at one -- so a slot taking X
-- targets must be read where a set of recipients fits, exactly as a printed
-- plural count must. True for a computed count for the same reason: nothing
-- bounds the number the board hands back.
plural :: SlotCount -> Bool
plural c = case c of
  Printed count -> TargetCount.plural count
  AnnouncedX -> True
  UpToAnnouncedX -> True
  Computed _ -> True

-- | The Quantity this count reads, where it reads one. The channel every walk
-- over a slot's numbers needs -- baking, renaming, CR 612.1's text change, and
-- the lints that ask which slots a card's numbers name -- beside the one
-- TargetSlot.amount already offers.
quantity :: SlotCount -> Maybe Quantity.Quantity
quantity c = case c of
  Printed _ -> Nothing
  AnnouncedX -> Nothing
  UpToAnnouncedX -> Nothing
  Computed count -> HowMany.quantity count

-- | `quantity` above's write side: rebuild the count with its Quantity mapped,
-- leaving a count that reads none alone.
mapQuantity :: (Quantity.Quantity -> Quantity.Quantity) -> SlotCount -> SlotCount
mapQuantity f c = case c of
  Printed count -> Printed count
  AnnouncedX -> AnnouncedX
  UpToAnnouncedX -> UpToAnnouncedX
  Computed (HowMany.Exactly q) -> Computed (HowMany.Exactly (f q))
  Computed (HowMany.UpTo q) -> Computed (HowMany.UpTo (fmap f q))
