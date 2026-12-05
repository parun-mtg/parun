{-# LANGUAGE Safe #-}

-- | The slots a Filter names (CR 700.2d's rename among them): one traversal
-- over Parun.Engine.Children, kept below Parun.Engine.Filter so a module
-- renaming slots need not wait for the matcher.
module Parun.Engine.BoundSlots where

import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotName as SlotName

-- The slots a Filter READS: `slotArities`' keys, which
-- Parun.Engine.Resolve.Slots.modeSlots folds over a mode's target slots, which
-- is what makes the card dataflow lint see a slot
-- named in a FILTER rather than in an effect: a card reading "that player" under
-- a condition that never binds one is then a failing test rather than a slot that
-- silently admits nothing. Parun.Engine.Resolve.Slots.replacementRowReads is the second,
-- behavioural consumer -- see overBoundSlotsWith.
boundSlots :: Filter.Filter Keyword.Type.Keyword -> Set.Set SlotName.SlotName
boundSlots = Const.getConst . overBoundSlots (Const.Const . Set.singleton)

-- Every slot a Filter NAMES, with the arity its atom reads it at, as one
-- traversal: `boundSlots` READS the names, `renameBound` REWRITES
-- them (CR 700.2d), `singularSlots` keeps the ones read as ONE, and `slotArities`
-- hands all of them to the dataflow and arity lints. One walk, because the
-- consumers disagreeing about which atoms name a slot is a live defect shape
-- (#2802), and the arities are Parun.Engine.Children.filterChildren's, so a new
-- atom naming a slot is named by -Werror there rather than absorbed. That matters beyond the lints:
-- Parun.Engine.Resolve.Slots.replacementRowReads decides which of the installing
-- resolution's bindings a waiting replacement CAPTURES through here, and
-- Parun.Engine.Target.jointlyJudged fires CR 601.2c's joint check on
-- boundSlots, which is the whole of what enforces ControllerRelatesToBound and
-- Shares CreatureType Bound (the offer widens for them).
--
-- The same descent Parun.Engine.Filter.bakeBound makes: a position that function does not bake is
-- a position this one must not report as read. NOT descended into: the Filter a
-- Keyword carries (CR 702.29e) and the one a CounterKind hides under a keyword
-- (CR 122.1b), whose evaluators supply no slots at all.
--
-- ONE: the atom asks a single thing of the slot -- CR 208.1's toughness, CR
-- 110.2's one controller or one player -- and answers nothing for a slot naming
-- several (Binding.onlyOne's doctrine; Parun.Engine.Filter.slotOneObject). MANY: the atom
-- takes the whole set the slot names (IsBound, Shares Name Bound and the rest).
-- AMOUNT: the slot holds a number (Context's boundAmounts), never a recipient.
overBoundSlotsWith :: (Applicative f) => (SlotArity.SlotArity -> SlotName.SlotName -> f SlotName.SlotName) -> Filter.Filter Keyword.Type.Keyword -> f (Filter.Filter Keyword.Type.Keyword)
overBoundSlotsWith f predicate = case predicate of
  -- The announced targets, holding no field: reported, never renamed.
  Filter.IsTarget -> fmap (const Filter.IsTarget) (f SlotArity.Many Binding.announcedTargets)
  _ -> Children.filterChildren (Children.descending (overBoundSlotsWith f)) {Children.slot = f} predicate

-- overBoundSlotsWith without the arity: CR 700.2d's rename.
overBoundSlots :: (Applicative f) => (SlotName.SlotName -> f SlotName.SlotName) -> Filter.Filter Keyword.Type.Keyword -> f (Filter.Filter Keyword.Type.Keyword)
overBoundSlots f = overBoundSlotsWith (const f)

-- Every slot a Filter names, each at the narrowest arity it is read at.
slotArities :: Filter.Filter Keyword.Type.Keyword -> Map.Map SlotName.SlotName SlotArity.SlotArity
slotArities = Map.fromListWith min . Const.getConst . overBoundSlotsWith (\arity slot -> Const.Const [(slot, arity)])

-- The slots a Filter reads as ONE object or ONE player -- the classification
-- Parun.Engine.Resolve.Slots.filterSlotsOf's arity lint and Parun.CardSpec's
-- clash lint both read.
singularSlots :: Filter.Filter Keyword.Type.Keyword -> Set.Set SlotName.SlotName
singularSlots = Map.keysSet . Map.filter (== SlotArity.One) . slotArities

-- Every slot NAME a Filter carries, rewritten. CR 700.2d's per-occurrence rename
-- is the caller (Parun.Engine.Modal.instanceScope): a mode chosen twice renames
-- its slots per occurrence, so a filter naming a SIBLING slot -- Fall of the
-- Hammer's "another target creature" is Not (IsBound "dealer") -- would otherwise
-- name occurrence 0's slot from occurrence 1 and read a binding that is not its
-- own. The function it is given is a PARTIAL rename (Modal.ownSlot): a name the
-- mode does not declare belongs to CR 603.2's environment, which no occurrence
-- copies, and must come back unchanged.
renameBound :: (SlotName.SlotName -> SlotName.SlotName) -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
renameBound rename = Identity.runIdentity . overBoundSlots (Identity.Identity . rename)
