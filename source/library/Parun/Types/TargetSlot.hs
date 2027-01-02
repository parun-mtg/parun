{-# LANGUAGE Safe #-}

module Parun.Types.TargetSlot where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.DivisionBound as DivisionBound
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.IllegalTarget as IllegalTarget
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection
import qualified Parun.Types.Together as Together
import qualified Parun.Types.TotalCap as TotalCap

-- | What a target slot may hold: a closed Pool of candidate recipients
-- (CR 115), narrowed by an open Filter (Nothing is the whole pool).
--
-- The printed "another" is a Filter.Not inside the Filter, over Filter.IsSource
-- for the ability's own source and Filter.IsBound for a sibling slot: two
-- instances of "target" may share by default (CR 601.2c).
data TargetSlot = MkTargetSlot
  { pool :: Pool.Pool,
    filter :: Maybe (Filter.Filter Keyword.Keyword),
    count :: SlotCount.SlotCount,
    -- | CR 202.3 / 601.2c: the computed number its Filter compares against, as EnclosingAmount.
    --
    -- Nothing makes that operand False. A bound that reads a slot is answered
    -- off the announcement, never off CR 113.7's source
    -- (data/scenarios/target's "the bound is the X the caster announced").
    amount :: Maybe Quantity.Quantity,
    -- | CR 115.1 / 601.2c: who announces this slot's targets; Nothing is the controller.
    --
    -- It does not move CR 109.5's "you": legality is still judged from the
    -- ability's controller (CR 702.11b).
    chooser :: Maybe SlotChooser.SlotChooser,
    -- | CR 601.2c: the slot announced once per player, "for each opponent"; Nothing is just once.
    perPlayer :: Maybe PlayerSlot.PlayerSlot,
    -- | CR 601.2d: the total divided among the targets, each getting at least one, if divided.
    divided :: Maybe Quantity.Quantity,
    -- | CR 601.2d: whether the targets get all of `divided` or up to it; Exactly if undivided.
    dividedBound :: DivisionBound.DivisionBound,
    -- | CR 601.2c: what the targets must share or keep apart, judged over the whole answer.
    together :: Maybe Together.Together,
    -- | CR 601.2c: the most the targets may sum to, judged over the whole answer, if capped.
    total :: Maybe TotalCap.TotalCap,
    -- | CR 601.2c / 602.2b: what a target must also be when first chosen, never read again.
    --
    -- (Enthralling Hold's ruling, 2020-06-23)
    asCast :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2c: whether the chooser names the targets or randomness does, and how it draws.
    selection :: TargetSelection.TargetSelection,
    -- | CR 608.2b: whether this slot counts toward "all its targets are now illegal".
    illegal :: IllegalTarget.IllegalTarget
  }
  deriving (Eq, Ord, Show)

-- The ordinary "target creature" slot: exactly one recipient.
required :: Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
required p f = MkTargetSlot p f (SlotCount.Printed TargetCount.one) Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing TargetSelection.ByChoice IllegalTarget.Removes

-- CR 115.6 / 601.2c: "up to N targets", the empty answer included.
upTo :: Natural.Natural -> Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
upTo n p f = MkTargetSlot p f (SlotCount.Printed (TargetCount.upTo n)) Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing TargetSelection.ByChoice IllegalTarget.Removes

-- CR 601.2c: "any number of target ...", bounded only by the board's
-- candidates.
anyNumber :: Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
anyNumber p f = MkTargetSlot p f (SlotCount.Printed TargetCount.anyNumber) Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing TargetSelection.ByChoice IllegalTarget.Removes

-- CR 601.2b / CR 601.2c: a slot taking exactly the X the caster announced.
announcedX :: Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
announcedX p f = MkTargetSlot p f SlotCount.AnnouncedX Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing TargetSelection.ByChoice IllegalTarget.Removes

-- CR 601.2c: the same slot with the computed bound its Filter compares against.
withAmount :: Quantity.Quantity -> TargetSlot -> TargetSlot
withAmount q slot = slot {amount = Just q}

-- CR 115.1: the same slot announced by somebody other than the ability's
-- controller.
chosenBy :: PlayerRef.PlayerRef -> TargetSlot -> TargetSlot
chosenBy who slot = slot {chooser = Just (SlotChooser.MkSlotChooser who Nothing)}

-- CR 601.2c: the same slot announced once per player the relation names,
-- `thatPlayer` naming that player for the slot's own Filter and pool.
forEachPlayer :: PlayerRelation.PlayerRelation -> SlotName.SlotName -> TargetSlot -> TargetSlot
forEachPlayer relation thatPlayer slot = slot {perPlayer = Just (PlayerSlot.MkPlayerSlot relation thatPlayer)}
