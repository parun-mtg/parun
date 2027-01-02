{-# LANGUAGE Safe #-}

-- | Whether a face's text reads the X its caster announces (CR 107.3a,
-- 107.3f), apart from the costs that print one.
module Parun.Engine.AnnouncedX where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.WithCounters as WithCounters

type Row = ReplacementEffect.ReplacementEffect Card.Type.Card Ability (Effect.Effect Card.Type.Card Ability)

type Ability = GrantedAbility.GrantedAbility Card.Type.Card

-- | CR 107.3f: does this text, and not a cost alone, have an X its caster's
-- choice fixes? Its spell, a printed loyalty of X, what it enters with (CR
-- 107.3m, a keyword's among it), and its abilities triggering on its cast or
-- entry. Never an activated ability's X (CR 107.3k) or another trigger's, each
-- its own. Parun.CardSpec's "every printing that reads X declares X, and vice
-- versa" holds it to the pool.
readBy :: Face.Face Card.Type.Card -> Bool
readBy face =
  let rows = Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects face)
      minted = Foldable.concatMap (\keyword -> Keyword.mintedReplacementsFor keyword 1) (Map.keys (Face.keywords face))
      spell = Face.spell face
   in Slots.hasRead StaticRead.ReadsX (Card.allEffects face)
        || Face.loyalty face == Just Loyalty.Variable
        || entryCountersRead slotted (rows <> minted)
        || entryRunsReadX rows
        || asCopyAmountRead (Quantity.hasRead StaticRead.ReadsX) rows
        || modalReads spell
        || Foldable.any Cost.hasVariable (announcedGateCosts spell)
        -- A clause's own "if" (Multiple Choice's "If X is 1") and a target's
        -- comparison against X itself (Punishment's "with mana value X").
        || Foldable.any (Foldable.any (Map.member Binding.variableX . Slots.conditionSlots) . Foldable.concatMap (Maybe.maybeToList . Clause.condition) . Mode.clauses) (Modal.Type.modes spell)
        || Foldable.any (Foldable.any (Set.member Binding.variableX . BoundSlots.boundSlots) . TargetSlot.filter) (Foldable.concatMap (Map.elems . Mode.targetSlots) (Modal.Type.modes spell))
        || Foldable.any (Quantity.hasRead StaticRead.ReadsX . CostReduction.perEach) (CastingCosts.costReductions (Face.castingCosts face))
        || entersTriggerReads (\modal -> modalReads modal || Slots.hasRead StaticRead.ReadsX (Modal.allEffects modal)) face
        || Foldable.any (\ability -> selfCast (TriggeredAbility.condition ability) && Slots.hasRead StaticRead.ReadsX (Modal.allEffects (TriggeredAbility.modal ability))) (Face.triggeredAbilities face)

slotted :: Quantity.Type.Quantity -> Bool
slotted = Set.member Binding.variableX . QuantitySlot.slots

-- CR 107.3i: a "when you cast this spell" trigger (CR 113.6k) reads the X of
-- the spell that is its source (Photon Blast Barrage).
selfCast :: TriggerCondition.TriggerCondition -> Bool
selfCast condition = case condition of
  TriggerCondition.SpellCast cast -> SpellCast.spell cast == ActingPermanent.Self
  _ -> False

-- | CR 107.3m: does an enters-the-battlefield trigger of this face read what
-- `readsOff` asks of a modal?
entersTriggerReads :: (Modal.Type.Modal Card.Type.Card Ability -> Bool) -> Face.Face Card.Type.Card -> Bool
entersTriggerReads readsOff =
  Foldable.any (\ability -> TriggeredAbility.condition ability == TriggerCondition.Enters EntersTrigger.defaultValue && readsOff (TriggeredAbility.modal ability)) . Face.triggeredAbilities

-- | A row with CR 614.1c's sequence of rewrites, as one row per member, for a
-- reader asking what any member holds.
entryMembers :: Row -> [Row]
entryMembers replacement = case replacement of
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> Foldable.concatMap (entryMembers . ReplacementEffect.EntryR . EntryR.MkEntryR matching) (NonEmpty.toList rewrites)
  _ -> [replacement]

-- | CR 614.1c / 107.3m: does a number of counters one of these rows has its
-- permanent enter with satisfy `readsOff`? A copy's additional counters (CR
-- 707.9e) among them.
entryCountersRead :: (Quantity.Type.Quantity -> Bool) -> [Row] -> Bool
entryCountersRead readsOff rows =
  Foldable.or $ do
    rewrite <- do
      ReplacementEffect.EntryR (EntryR.MkEntryR _ r) <- rows
      pure r
    wc <- case rewrite of
      EntryRewrite.WithCounters w -> [w]
      EntryRewrite.ChoiceOfCounters choice -> [ChoiceOfCounters.from choice]
      EntryRewrite.EntersWith e -> Maybe.maybeToList (EntersWith.counters e)
      EntryRewrite.OrTapped o -> Maybe.maybeToList (OrTapped.counters o)
      EntryRewrite.AsCopy asCopy -> Maybe.mapMaybe CopyClause.counters (AsCopy.clauses asCopy)
      _ -> []
    fmap readsOff (Map.elems (WithCounters.counters wc))

-- CR 614.1c / 107.3m: does one of these rows read X in effects it runs
-- (Neverwinter Hydra's "roll X d6") or in an exile (Frankenstein's Monster)?
entryRunsReadX :: [Row] -> Bool
entryRunsReadX rows =
  Foldable.or $ do
    ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) <- rows
    pure $ case rewrite of
      EntryRewrite.RunEffects _ effects -> Slots.hasRead StaticRead.ReadsX (Foldable.toList effects)
      EntryRewrite.ExileFromGraveyard exile -> Foldable.any slotted (Foldable.toList (HowMany.quantity (ExileFromGraveyard.count exile)) <> [ExileFromGraveyard.each exile])
      _ -> False

-- | CR 707.5: does an amount bounding the copy one of these rows offers satisfy
-- `readsOff`?
asCopyAmountRead :: (Quantity.Type.Quantity -> Bool) -> [Row] -> Bool
asCopyAmountRead readsOff rows =
  Foldable.or $ do
    asCopy <- do
      ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy a)) <- rows
      pure a
    fmap readsOff (AsCopy.count asCopy : Maybe.maybeToList (AsCopy.amount asCopy))

-- | Does this modal read the announced X (CR 601.2b) somewhere Slots.hasRead
-- cannot see, that one walking effects: a target slot's count (CR 601.2c,
-- Rot-Curse Rakshasa), a slot's CR 202.3 computed BOUND (Stir the Grave), CR
-- 601.2d's divided TOTAL (Rolling Thunder), or CR 700.2's mode count (Doomsday
-- Confluence)?
modalReads :: Modal.Type.Modal Card.Type.Card Ability -> Bool
modalReads modal =
  let slotReads slot = countReads (TargetSlot.count slot) || Foldable.any slotted (Maybe.maybeToList (TargetSlot.amount slot) <> Maybe.maybeToList (TargetSlot.divided slot) <> Slots.totalCapQuantities (TargetSlot.total slot))
   in selectionReads (Modal.Type.selection modal) || Foldable.any slotReads (Modal.allTargetSlots modal)

-- CR 700.2: does this mode count read the announced X?
selectionReads :: ModeSelection.ModeSelection -> Bool
selectionReads selection = case selection of
  ModeSelection.ChooseExactly _ -> False
  ModeSelection.ChooseExactlyWithRepeats quantity -> slotted quantity
  ModeSelection.ChooseBetween _ -> False
  ModeSelection.ChooseBetweenWithRepeats _ -> False
  ModeSelection.ChooseInstead ci -> selectionReads (ChooseInstead.ordinary ci) || selectionReads (ChooseInstead.instead ci)
  ModeSelection.ChooseUpTo quantity -> slotted quantity
  ModeSelection.ChooseOptionally inner -> selectionReads inner
  ModeSelection.ChooseExactlyAtRandom _ -> False
  ModeSelection.ChoosePawprints cp -> slotted (ChoosePawprints.most cp)

-- | CR 601.2c with CR 601.2b: does this slot's count read the announced X?
countReads :: SlotCount.SlotCount -> Bool
countReads count = case count of
  SlotCount.Printed _ -> False
  SlotCount.AnnouncedX -> True
  SlotCount.UpToAnnouncedX -> True
  SlotCount.Computed howMany -> Foldable.any slotted (HowMany.quantity howMany)

-- | The CR 118.12 costs whose {X} reads the announcement (CR 107.3a): every
-- gate but one naming its own X (PayGate.x).
announcedGateCosts :: Modal.Type.Modal Card.Type.Card Ability -> [Cost.Type.Cost Keyword.Type.Keyword]
announcedGateCosts = Foldable.concatMap (NonEmpty.toList . CostChoice.unwrap . PayGate.cost) . filter (Maybe.isNothing . PayGate.x) . gatesOf

-- | Every CR 118.12 gate this payload offers, over every mode and clause and
-- every CR 608.2f loop's per-member offer.
gatesOf :: Modal.Type.Modal Card.Type.Card Ability -> [PayGate.PayGate]
gatesOf modal =
  let loopGates effect = case effect of
        Effect.ForEach loop -> Maybe.maybeToList (ForEach.payGate loop) <> Foldable.concatMap loopGates (Children.loopBodies loop)
        Effect.Repeat loop -> Maybe.maybeToList (Repeat.payGate loop) <> Foldable.concatMap loopGates (Repeat.body loop <> Repeat.ifDone loop <> Repeat.ifAgain loop)
        Effect.ForEachNumber loop -> Maybe.maybeToList (ForEachNumber.payGate loop) <> Foldable.concatMap loopGates (ForEachNumber.body loop)
        _ -> []
   in Foldable.concatMap (Maybe.mapMaybe Clause.payGate . Foldable.toList . Mode.clauses) (Modal.Type.modes modal)
        <> Foldable.concatMap loopGates (Modal.allEffects modal)
