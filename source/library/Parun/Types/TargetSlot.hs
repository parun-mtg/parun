{-# LANGUAGE Safe #-}

module Parun.Types.TargetSlot where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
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
import qualified Parun.Types.Together as Together
import qualified Parun.Types.TotalCap as TotalCap

-- | What a target slot may hold: a closed Pool of candidate recipients (CR 115),
-- narrowed by an open Filter (Nothing = the whole pool, e.g. bare "target
-- creature"). This retires the whole hand-carved family of colour- and
-- type-restricted target constructors (#40): each is now one data value.
--
-- The printed "another" is not a third field: it is a Filter.Not inside the
-- Filter, which is what makes the exclusion agree with the Pool's own recipient
-- tagging. A separate field was applied by deleting a Recipient.ToObject, which
-- never matched the ToCreature tags a Creatures pool produces, so "another
-- target creature" did not exclude itself.
--
-- WHAT it excludes is what the printed word points at, and the two readings are
-- different atoms: Filter.IsSource for the ability's own source (Flensing
-- Raptor's "another target creature you control"), and Filter.IsBound for a
-- SIBLING slot of the same announcement (Fall of the Hammer's second slot,
-- "another target creature"). Rule 601.2c makes
-- sharing between two instances of "target" the default, so the second is a
-- restriction the card writes rather than one the machinery imposes;
-- Parun.Engine.Target.jointlyJudged is where an announcement carrying one is
-- judged whole.
--
-- HOW MANY the slot takes is the `count` field (CR 601.2c), which covers CR
-- 115.6's "up to one", every larger count, "any number of target ..." -- that
-- one by naming no maximum -- CR 601.2b's announced X, exactly or up to it, and
-- up to a number the board computes. On the slot and not on the mode, because a card makes the call per slot
-- -- Explosive Entry's artifact and creature slots are separately optional.
--
-- `filter` shadows the Prelude's, for the reason Parun.Types.Count's does.
data TargetSlot = MkTargetSlot
  { pool :: Pool.Pool,
    filter :: Maybe (Filter.Filter Keyword.Keyword),
    count :: SlotCount.SlotCount,
    -- | CR 202.3 / 601.2c: the COMPUTED number this slot's Filter compares a
    -- candidate's mana value (Celestine, the Living Saint's "mana value X or
    -- less"), power (Spawnbroker) or count of counters (Figure of Destiny
    -- Avatar) against, read by Filter.Measures' and Filter.HasCounters'
    -- EnclosingAmount and evaluated at Parun.Engine.Target.slotContext.
    --
    -- On the slot, since a Quantity inside Filter would close a module cycle.
    -- The operand is vacuously False against a Nothing here, and
    -- Parun.CardSpec's position lint keeps a card from writing one into a slot
    -- that names no amount.
    --
    -- A bound that reads a SLOT is answered off the ANNOUNCEMENT, through
    -- Filter.Context's boundAmounts, rather than off CR 113.7's source:
    -- data/scenarios/target's "CR 603.2 whole card: the bound is the damage the
    -- event carried" and "CR 601.2c whole card: the bound is the X the caster
    -- announced" prove both announcements.
    amount :: Maybe Quantity.Quantity,
    -- | CR 115.1 / 601.2c: WHO announces this slot's targets -- Cuombajj
    -- Witches' "any target of an opponent's choice" -- and the slot that seat
    -- is bound under for the slot's own Filter (SlotChooser.slot; Evangelize).
    -- Nothing is the controller.
    --
    -- Never a seat by id: a slot names its chooser by relation to the
    -- controller, or through a binding the announcement holds by then (CR
    -- 603.2's trigger event, or a slot the controller announced first, CR
    -- 602.3b). Parun.Engine.Target.chooserOf resolves it.
    --
    -- It does NOT move CR 109.5's "you": legality is still judged from the
    -- ability's controller (CR 702.11b). What the slot admits changes only
    -- where SlotChooser.slot binds that seat:
    -- Parun.Engine.Target.admittedListGiven offers the union over every seat
    -- that could announce, askChooser narrows it to the one that does, and
    -- stampChoosers binds that seat for CR 608.2b's re-check.
    chooser :: Maybe SlotChooser.SlotChooser,
    -- | CR 601.2c: "for each opponent, ... target ... that player controls" --
    -- the slot announced once per player, each copy with its own "that player"
    -- (Parun.Engine.Target.announcedSlots). Nothing is one ordinary slot.
    perPlayer :: Maybe PlayerSlot.PlayerSlot,
    -- | CR 601.2d: the total the caster divides among this slot's targets as
    -- the spell is cast, each target getting at least one (Forked Lightning's
    -- "4 damage divided as you choose"); Quantity.Share reads a target's part.
    -- Nothing is an undivided slot.
    divided :: Maybe Quantity.Quantity,
    -- | CR 601.2d: whether the targets get all of `divided` or up to it.
    -- Exactly on an undivided slot, which Parun.CardSpec's division lint
    -- holds card data to.
    dividedBound :: DivisionBound.DivisionBound,
    -- | CR 601.2c: what this slot's targets must share or keep apart, judged
    -- over the whole answer (Parun.Engine.Target.togetherRefused). Nothing
    -- relates no two of them.
    together :: Maybe Together.Together,
    -- | CR 601.2c: the most this slot's targets may sum to, judged over the
    -- whole answer (Parun.Engine.Target.totalRefused) -- Fire Lord Sozin's
    -- "with total mana value X or less". Nothing caps no total.
    total :: Maybe TotalCap.TotalCap,
    -- | CR 601.2c / 602.2b: what a target must also be when first chosen as the
    -- spell is cast or the ability activated (Parun.Engine.Target.announcedSlots),
    -- never read on resolution, on a changed target or by an attachment
    -- (Enthralling Hold's ruling; Keeper of the Flame's).
    asCast :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2c: whether the chooser names this slot's targets or randomness
    -- does among the legal ones (Furnace Layer's "select target player at
    -- random"), drawn by Parun.Engine.Target.askChooser.
    selection :: CardSelection.CardSelection,
    -- | CR 608.2b: whether this slot counts toward "all its targets are now
    -- illegal" (Parun.Engine.Resolve.fizzles).
    illegal :: IllegalTarget.IllegalTarget
  }
  deriving (Eq, Ord, Show)

-- The ordinary "target creature" slot: exactly one recipient. Named because
-- almost every slot in the engine and the corpus is one, so writing the count out
-- at each would bury the handful that are not.
required :: Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
required p f = MkTargetSlot p f (SlotCount.Printed TargetCount.one) Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing CardSelection.ByChoice IllegalTarget.Removes

-- CR 115.6 / 601.2c's "up to N targets": a slot the caster may fill any number of
-- times up to N, the empty answer included.
upTo :: Natural.Natural -> Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
upTo n p f = MkTargetSlot p f (SlotCount.Printed (TargetCount.upTo n)) Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing CardSelection.ByChoice IllegalTarget.Removes

-- CR 601.2c's "any number of target ...": the same slot with no printed ceiling,
-- so the board's candidates are the only bound.
anyNumber :: Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
anyNumber p f = MkTargetSlot p f (SlotCount.Printed TargetCount.anyNumber) Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing CardSelection.ByChoice IllegalTarget.Removes

-- CR 601.2c with CR 601.2b: a slot taking exactly the X the caster announced
-- ("each of X target creatures", Rot-Curse Rakshasa).
announcedX :: Pool.Pool -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot
announcedX p f = MkTargetSlot p f SlotCount.AnnouncedX Nothing Nothing Nothing Nothing DivisionBound.Exactly Nothing Nothing Nothing CardSelection.ByChoice IllegalTarget.Removes

-- CR 601.2c: the same slot with the computed bound its Filter compares against --
-- see `amount` above. Separate from the three builders so that the slots that
-- name no amount, which is almost every slot, stay spelled as they were.
withAmount :: Quantity.Quantity -> TargetSlot -> TargetSlot
withAmount q slot = slot {amount = Just q}

-- CR 115.1's default overridden: the same slot announced by somebody other than
-- the ability's controller. Separate from the four builders above so that the
-- slots the controller chooses, which is almost every slot, stay spelled as they
-- were.
chosenBy :: PlayerRef.PlayerRef -> TargetSlot -> TargetSlot
chosenBy who slot = slot {chooser = Just (SlotChooser.MkSlotChooser who Nothing)}

-- CR 601.2c's "for each opponent": the same slot announced once per player the
-- relation names, `thatPlayer` naming that player for the slot's own Filter and pool.
forEachPlayer :: PlayerRelation.PlayerRelation -> SlotName.SlotName -> TargetSlot -> TargetSlot
forEachPlayer relation thatPlayer slot = slot {perPlayer = Just (PlayerSlot.MkPlayerSlot relation thatPlayer)}
