{-# LANGUAGE Safe #-}

-- Mode-scoped structural reads over a Modal payload (CR 700.2), shared by the
-- spell (Face.spell) and both ability types. Parun.Engine.Card imports THIS, so
-- nothing here can import Parun.Engine.Game, or Parun.Engine.Quantity, which
-- reads a board and so sits above it.
module Parun.Engine.Modal where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.ZoneScope as ZoneScope
import qualified Text.Read as Read

-- Each mode's effects, in printed order (CR 608.2c), one inner list per mode:
-- flattening would fuse two alternatives into one. selectionClauses is what CR
-- 700.2's selection makes of it.
modeEffects :: Modal.Modal card ability -> [[Effect.Effect card ability]]
modeEffects m = fmap (Foldable.toList . Mode.allEffects) (Foldable.toList (Modal.modes m))

-- In printed order (CR 608.2c), then the shared clauses'.
allEffects :: Modal.Modal card ability -> [Effect.Effect card ability]
allEffects m = Foldable.concat (modeEffects m) <> Foldable.toList (Mode.allEffects (sharedMode m))

-- CR 608.2c: the shared clauses (Modal.shared) as a mode declaring no target
-- slot of its own, which is how chosenModes hands them to the resolvers.
sharedMode :: Modal.Modal card ability -> Mode.Mode card ability
sharedMode m = Mode.MkMode {Mode.clauses = Modal.shared m, Mode.targetSlots = Map.empty}

-- The instance sharedMode runs as: one past the last printed mode, so it sorts
-- after them (CR 608.2c) and its answers are keyed apart from theirs.
sharedInstance :: Modal.Modal card ability -> ModeInstance.ModeInstance
sharedInstance m = ModeInstance.MkModeInstance {ModeInstance.splice = 0, ModeInstance.index = ModeIndex.MkModeIndex (modeCount m), ModeInstance.occurrence = 0, ModeInstance.shared = True}

-- CR 700.2/700.2a: every way this payload's SELECTION could be satisfied, one
-- inner list per legal set of modes, each flattened into printed order. A
-- choose-two ability's option is a PAIR of modes.
--
-- CLAUSES rather than effects, because CR 608.2c's gate rides the clause
-- (Clause.condition) and the caller holds the board to read it against.
--
-- Targeting is not consulted, so CR 700.2a's illegal modes do not narrow the
-- list: CR 605.1a keeps a targeting ability from being a mana ability.
selectionClauses :: Modal.Modal card ability -> [[Clause.Clause card ability]]
selectionClauses m =
  let enumerate = if allowsRepeats m then combinationsWithRepeats else combinations
      modeClauses = fmap (Foldable.toList . Mode.clauses) (Foldable.toList (Modal.modes m))
      withShared picked = Foldable.concat picked <> (if Foldable.null picked then [] else Foldable.toList (Modal.shared m))
   in fmap withShared (Foldable.concatMap (\n -> enumerate n modeClauses) (selectionSizes (modeCount m) (Modal.selection m)))

-- CR 700.2d's default: the size-n SUBLISTS, taken without repetition and keeping
-- the printed order -- not the size-n sequences.
combinations :: Natural.Type.Natural -> [a] -> [[a]]
combinations n xs
  | n == 0 = [[]]
  | otherwise = case xs of
      [] -> []
      h : t -> fmap (h :) (combinations (n - 1) t) <> combinations n t

-- CR 700.2d's exception: the size-n MULTISUBSETS, keeping the printed order, the
-- same element's copies adjacent. Unlike combinations, a single option satisfies
-- any n.
combinationsWithRepeats :: Natural.Type.Natural -> [a] -> [[a]]
combinationsWithRepeats n xs
  | n == 0 = [[]]
  | otherwise = case xs of
      [] -> []
      -- `h : t` on the left rather than `t`: taking h does not consume it, so h
      -- remains available to the smaller selection.
      h : t -> fmap (h :) (combinationsWithRepeats (n - 1) (h : t)) <> combinationsWithRepeats n t

-- The union of every mode's target slots. A CardSpec lint rejects the card whose
-- two modes declare one name, which this union would collapse into one entry.
allTargetSlots :: Modal.Modal card ability -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
allTargetSlots m = Map.unions (fmap Mode.targetSlots (Foldable.toList (Modal.modes m)))

-- CR 700.2d: the slot a given INSTANCE of a chosen mode fills. Two instances of
-- one repeated mode need two slots, or the second choice would overwrite the
-- first.
--
-- Occurrence 0 keeps the PRINTED name. Later occurrences take a suffix a card
-- cannot print: Parun.CardSpec rejects a declared slot name containing '#'.
--
-- A spliced card's slots (CR 702.47d) take a suffix naming which spliced card
-- they came from.
instanceSlot :: ModeInstance.ModeInstance -> SlotName.SlotName -> SlotName.SlotName
instanceSlot mi slot =
  let spliced = case ModeInstance.splice mi of
        0 -> ""
        k -> "#splice" <> show k
      repeated = case ModeInstance.occurrence mi of
        0 -> ""
        k -> "#" <> show k
   in case spliced <> repeated of
        "" -> slot
        suffix -> SlotName.MkSlotName (SlotName.unwrap slot <> Text.pack suffix)

-- CR 601.2c: the slot one player's copy of a "for each opponent" slot is
-- announced and bound under (Parun.Types.TargetSlot's perPlayer). A suffix a card
-- cannot print, for instanceSlot's reason, so perPlayerOf reads it back.
perPlayerSlot :: SlotName.SlotName -> PlayerId.PlayerId -> SlotName.SlotName
perPlayerSlot slot pid = SlotName.MkSlotName (SlotName.unwrap slot <> perPlayerMark <> Text.pack (show (PlayerId.unwrap pid)))

perPlayerOf :: SlotName.SlotName -> Maybe (SlotName.SlotName, PlayerId.PlayerId)
perPlayerOf name =
  let (prefix, digits) = Text.Extra.breakOnEnd perPlayerMark (SlotName.unwrap name)
   in do
        base <- Text.stripSuffix perPlayerMark prefix
        pid <- Read.readMaybe (Text.unpack digits)
        pure (SlotName.MkSlotName base, PlayerId.MkPlayerId pid)

perPlayerMark :: Text.Text
perPlayerMark = Text.pack "#player"

-- CR 608.2c/700.2: the CHOSEN modes, each with its ModeInstance, then the shared
-- clauses (sharedMode) when any mode was chosen. Out-of-range indices
-- contribute nothing.
--
-- The ORDER is what CR 702.42b demands of an entwined spell, and CR 700.2d of a
-- repeated mode: ModeIndex order IS printed order, and instancesOf sorts.
chosenModes :: Seq.Seq ModeIndex.ModeIndex -> Modal.Modal card ability -> [(ModeInstance.ModeInstance, Mode.Mode card ability)]
chosenModes chosen m =
  let modeAt mi = fmap ((,) mi) (modeAtIndex (ModeInstance.index mi) m)
      shared = Monad.guard (not (Seq.null (Modal.shared m)) && not (Seq.null chosen)) *> [(sharedInstance m, sharedMode m)]
   in Maybe.mapMaybe modeAt (instancesOf chosen) <> shared

-- The chosen indices numbered by occurrence, sorted (CR 608.2c). The slots and
-- the modes must agree instance for instance, so both read it.
instancesOf :: Seq.Seq ModeIndex.ModeIndex -> [ModeInstance.ModeInstance]
instancesOf chosen =
  let number seen indices = case indices of
        [] -> []
        idx : rest ->
          let k = Maybe.fromMaybe 0 (Map.lookup idx seen)
           in ModeInstance.MkModeInstance 0 idx k False : number (Map.insert idx (k + 1) seen) rest
   in number Map.empty (List.sort (Foldable.toList chosen))

-- modeAtIndex, answering sharedMode at sharedInstance's index.
resolvingModeAt :: ModeIndex.ModeIndex -> Modal.Modal card ability -> Maybe (Mode.Mode card ability)
resolvingModeAt idx m
  | idx == ModeInstance.index (sharedInstance m), not (Seq.null (Modal.shared m)) = Just (sharedMode m)
  | otherwise = modeAtIndex idx m

modeAtIndex :: ModeIndex.ModeIndex -> Modal.Modal card ability -> Maybe (Mode.Mode card ability)
modeAtIndex (ModeIndex.MkModeIndex n) m = Seq.lookup (Natural.toIntSaturating n) (Modal.modes m)

-- CR 608.2c/700.2: only the CHOSEN modes' effects, a mode chosen twice
-- contributing its effects twice (CR 700.2d). A CLASSIFICATION read, which drops
-- the clauses' optionality; resolution goes through chosenModes instead.
modesEffects :: Seq.Seq ModeIndex.ModeIndex -> Modal.Modal card ability -> [Effect.Effect card ability]
modesEffects chosen m = Foldable.concatMap (\(_, _, clause) -> Foldable.toList (Clause.effects clause)) (modesClauses chosen m)

-- CR 701.6a: does a mode chosen, or any while none is (CR 601.2b), counter
-- what may be a spell, for Filter.WouldCounterSpell? A CLASSIFICATION read, as
-- modesEffects is: a payment, a "may" or an "if" before it changes nothing. Not
-- asked what it targets
-- (docs/decisions/which-spells-would-counter-a-spell.md).
countersSpell :: Seq.Seq ModeIndex.ModeIndex -> Modal.Modal card ability -> Bool
countersSpell chosen modal =
  let asked = if Seq.null chosen then Foldable.toList (Modal.modes modal) else Maybe.mapMaybe (\n -> modeAtIndex n modal) (Foldable.toList chosen)
      holdsSpells target = Foldable.elem (TargetSlot.pool target) [Pool.Spells, Pool.SpellsAndAbilities, Pool.SpellsAndPermanents]
      -- A slot that is no target's is one a loop binds (Whirlwind Denial).
      reaches slots ref = case ref of
        ObjectRef.InSlot slot | Just target <- Map.lookup slot slots -> holdsSpells target
        ObjectRef.EachAbility _ -> False
        _ -> True
      counters slots effect = case effect of
        Effect.Counter counter -> reaches slots (Counter.ref counter)
        _ -> Monoid.getAny (Const.getConst (Children.effectChildren Children.effectLeaves {Children.onEffect = Const.Const . Monoid.Any . counters slots} effect))
   in Foldable.any (\mode -> Foldable.any (Foldable.any (counters (Mode.targetSlots mode)) . Clause.effects) (Mode.clauses mode)) asked

modesClauses :: Seq.Seq ModeIndex.ModeIndex -> Modal.Modal card ability -> [(ModeInstance.ModeInstance, ClauseIndex.ClauseIndex, Clause.Clause card ability)]
modesClauses chosen m = Foldable.concatMap (\(mi, mode) -> zipWith (\n clause -> (mi, ClauseIndex.MkClauseIndex n, clause)) [0 ..] (Foldable.toList (Mode.clauses mode))) (chosenModes chosen m)

-- CR 601.2c/700.2c: only the CHOSEN modes' target slots (union), each instance's
-- slots under instanceSlot's name. Two modes may be chosen at once (CR 702.42a),
-- so a CardSpec lint keeps a card whose modes share a slot name out of the pool,
-- and instanceSlot keeps one mode's repeats from colliding.
modesTargetSlots :: Seq.Seq ModeIndex.ModeIndex -> Modal.Modal card ability -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
modesTargetSlots chosen m = Map.unions (fmap (\mi -> instanceTargetSlots mi m) (instancesOf chosen))

-- One chosen instance's target slots, renamed under that instance's slot
-- names. The inverse of the projection instanceView applies before running
-- the instance's effects, which still read the printed names.
--
-- The KEYS are not the whole rename: a slot's pool (Parun.Types.ZoneScope's
-- InSlot), its FILTER (Parun.Types.Filter's IsBound) and its CR 202.3 computed
-- bound may each name a sibling slot by its printed name. Renaming the keys
-- alone would leave occurrence 1 reading occurrence 0's answer. instanceScope
-- below is that half.
instanceTargetSlots :: ModeInstance.ModeInstance -> Modal.Modal card ability -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
instanceTargetSlots mi m = maybe Map.empty (modeInstanceTargetSlots mi) (modeAtIndex (ModeInstance.index mi) m)

-- instanceTargetSlots with the mode already in hand. ONE builder, because the
-- announcement's map and CR 608.2b's re-check's map must agree about which slot
-- belongs to which occurrence.
modeInstanceTargetSlots :: ModeInstance.ModeInstance -> Mode.Mode card ability -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
modeInstanceTargetSlots mi mode =
  let declared = Map.keysSet (Mode.targetSlots mode)
   in Map.mapKeys (instanceSlot mi) (fmap (instanceScope (ownSlot mi declared)) (Mode.targetSlots mode))

-- CR 700.2d's rename NARROWED to the names the mode itself declares. Every
-- other name a slot points at belongs to someone else's namespace (CR 603.2's
-- event bindings, CR 113.7's source, "you"), and renaming one would leave an
-- atom no environment is keyed by.
--
-- This makes the ORDER of the rename and CR 603.2's bake irrelevant:
-- Parun.Engine.Engine.placeBorne bakes then renames and
-- Parun.Engine.Resolve.resolveModesWith renames then bakes (Parun.ModalSpec's
-- "CR 700.2d a repeated mode on a trigger keeps reading the trigger's own bound
-- player").
ownSlot :: ModeInstance.ModeInstance -> Set.Set SlotName.SlotName -> SlotName.SlotName -> SlotName.SlotName
ownSlot mi declared slot = if Set.member slot declared then instanceSlot mi slot else slot

-- CR 700.2d applied to the slot NAMES a target slot carries, so everything the
-- slot points at follows its mode's occurrence as the key does.
instanceScope :: (SlotName.SlotName -> SlotName.SlotName) -> TargetSlot.TargetSlot -> TargetSlot.TargetSlot
instanceScope rename slot =
  slot
    { TargetSlot.pool = instancePool rename (TargetSlot.pool slot),
      TargetSlot.filter = fmap (BoundSlots.renameBound rename) (TargetSlot.filter slot),
      TargetSlot.asCast = fmap (BoundSlots.renameBound rename) (TargetSlot.asCast slot),
      TargetSlot.amount = fmap (QuantitySlot.renameSlots rename) (TargetSlot.amount slot),
      TargetSlot.divided = fmap (QuantitySlot.renameSlots rename) (TargetSlot.divided slot),
      TargetSlot.total = fmap (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap (QuantitySlot.renameSlots rename weight) (QuantitySlot.renameSlots rename most)) (TargetSlot.total slot),
      TargetSlot.count = SlotCount.mapQuantity (QuantitySlot.renameSlots rename) (TargetSlot.count slot)
    }

instancePool :: (SlotName.SlotName -> SlotName.SlotName) -> Pool.Pool -> Pool.Pool
instancePool rename pool = case pool of
  Pool.CardsInGraveyard scope -> Pool.CardsInGraveyard (instanceZoneScope rename scope)
  Pool.CardsInGraveyardAnd partner scope -> Pool.CardsInGraveyardAnd partner (instanceZoneScope rename scope)
  Pool.Creatures -> pool
  Pool.Players -> pool
  Pool.AnyTarget -> pool
  Pool.Permanents -> pool
  Pool.Spells -> pool
  Pool.Abilities -> pool
  Pool.SpellsAndPermanents -> pool
  Pool.SpellsAndAbilities -> pool
  Pool.PlayersAndPlaneswalkers -> pool
  Pool.PermanentsAnd _ -> pool
  Pool.CardsInExile -> pool
  Pool.CardsInAnte -> pool
  Pool.CardsInHand -> pool

instanceZoneScope :: (SlotName.SlotName -> SlotName.SlotName) -> ZoneScope.ZoneScope -> ZoneScope.ZoneScope
instanceZoneScope rename scope = case scope of
  ZoneScope.Scoped _ -> scope
  ZoneScope.InSlot slot -> ZoneScope.InSlot (rename slot)
  ZoneScope.ControllerOfBound slot blocker -> ZoneScope.ControllerOfBound (rename slot) (fmap rename blocker)
  ZoneScope.BoundPlayer _ -> scope

-- CR 700.2d: the binding-shaped environment ONE chosen instance's effects
-- read.
--
-- - This instance's own slots appear under their PRINTED names, which is what
--   an effect names.
-- - Every OTHER chosen instance's slots are removed, so the second instance of
--   a repeated mode cannot see the first's target and silently reuse it. This
--   also removes a DIFFERENT chosen mode's slots, which the CardSpec read lint
--   already forbids a mode from reading (CR 700.2c).
-- - Everything that is not a chosen mode's target slot passes through: the
--   reserved bindings, CR 303.4a's enchant slot, and any slot this resolution
--   has defined.
--
-- A slot a mode DEFINES (MoveToZone's, Create's, ...) is kept apart by
-- Parun.Engine.Resolve.withDefinedSlots instead: those slots have readers that
-- never come through this function.
--
-- Generic in the value so one function projects the legality map and the target
-- map and they cannot disagree.
--
-- `allSlots` is every chosen instance's slots (modesTargetSlots, already
-- instance-named); `printed` is this instance's own mode's slots, under the
-- names the card prints. Taken as arguments because a spell's `allSlots` also
-- carries CR 303.4a's enchant slot, which must survive the projection.
--
-- A "for each opponent" slot's per-player copies (perPlayerSlot) are folded
-- back under the slot's own name first, with (<>). `allSlots` is the UNSPLIT
-- map, naming the slot and not its copies.
--
-- The shared instance (ModeInstance.shared) reads instead every chosen instance
-- of its own text, each folded back under its printed name with (<>).
instanceView :: (Semigroup v) => Map.Map SlotName.SlotName TargetSlot.TargetSlot -> ModeInstance.ModeInstance -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName v -> Map.Map SlotName.SlotName v
instanceView allSlots mi printed env =
  let gathered = Map.mapKeysWith (<>) (\slot -> maybe slot fst (perPlayerOf slot)) env
      renamed = Maybe.mapMaybe (\slot -> fmap ((,) slot) (Map.lookup (instanceSlot mi slot) gathered)) (Map.keys printed)
      ownText slot = case instanceOf slot of
        (base, splice, _) | splice == ModeInstance.splice mi -> Just base
        _ -> Nothing
      folded = Map.fromListWith (<>) (Maybe.mapMaybe (\(slot, v) -> fmap (\base -> (base, v)) (ownText slot)) (Map.toList (Map.restrictKeys gathered (Map.keysSet allSlots))))
   in if ModeInstance.shared mi
        then Map.union folded (Map.withoutKeys gathered (Map.keysSet allSlots))
        else Map.union (Map.fromList renamed) (Map.withoutKeys gathered (Map.keysSet allSlots))

-- instanceSlot's inverse: the printed name, the splice and the occurrence. A
-- printed name holds no '#' (Parun.CardSpec), so each suffix is the text after
-- one.
instanceOf :: SlotName.SlotName -> (SlotName.SlotName, Natural.Type.Natural, Natural.Type.Natural)
instanceOf name =
  let suffixed :: Text.Text -> Text.Text -> (Text.Text, Natural.Type.Natural)
      suffixed tag text = case Text.Extra.breakOnEnd (Text.pack "#") text of
        (prefix, digits) | Just stem <- Text.stripSuffix (Text.pack "#") prefix, Just k <- Text.stripPrefix tag digits, Just n <- Read.readMaybe (Text.unpack k) -> (stem, n)
        _ -> (text, 0)
   in case suffixed Text.empty (SlotName.unwrap name) of
        (rest, occurrence) -> case suffixed (Text.pack "splice") rest of
          (base, splice) -> (SlotName.MkSlotName base, splice, occurrence)

settledCount :: Quantity.Quantity -> Maybe Natural.Type.Natural
settledCount quantity = case quantity of
  Quantity.Literal n -> Just (Integer.toNaturalSaturating n)
  _ -> Nothing

-- CR 700.2: the FEWEST modes a selection satisfying this instruction may name.
leastOf :: ModeSelection.ModeSelection -> Natural.Type.Natural
leastOf selection = case selection of
  ModeSelection.ChooseExactly n -> n
  ModeSelection.ChooseExactlyWithRepeats q -> Maybe.fromMaybe 0 (settledCount q)
  ModeSelection.ChooseBetween cb -> ChooseBetween.least cb
  ModeSelection.ChooseBetweenWithRepeats cb -> ChooseBetween.least cb
  ModeSelection.ChooseInstead ci -> min (leastOf (ChooseInstead.ordinary ci)) (leastOf (ChooseInstead.instead ci))
  ModeSelection.ChooseUpTo _ -> 0
  ModeSelection.ChooseOptionally _ -> 0
  ModeSelection.ChooseExactlyAtRandom n -> n
  -- As many of its dearest mode as an exact total takes.
  ModeSelection.ChoosePawprints cp -> case (leastWorth selection, Foldable.toList (ChoosePawprints.pawprints cp)) of
    (worth, _ : _) | worth > 0 -> let dearest = max 1 (Foldable.maximum (ChoosePawprints.pawprints cp)) in div (worth + dearest - 1) dearest
    _ -> 0

-- CR 700.2: the least the modes chosen may be worth: a pawprint selection's
-- whole budget where they must total it, and none for any other, or while that
-- budget is unsettled.
leastWorth :: ModeSelection.ModeSelection -> Natural.Type.Natural
leastWorth selection = case selection of
  ModeSelection.ChoosePawprints cp | ChoosePawprints.exact cp -> Maybe.fromMaybe 0 (settledCount (ChoosePawprints.most cp))
  _ -> 0

-- CR 700.2: the MOST modes a selection satisfying this instruction may name.
-- Nothing for an unsettled ChooseUpTo, ChooseExactlyWithRepeats or
-- ChoosePawprints, which could still compute any number. CR 700.2i's budget for
-- a pawprint selection, every mode being worth at least one
-- (Parun.Types.ChoosePawprints), and the modes it does not count beside.
mostOf :: ModeSelection.ModeSelection -> Maybe Natural.Type.Natural
mostOf selection = case selection of
  ModeSelection.ChooseExactly n -> Just n
  ModeSelection.ChooseExactlyWithRepeats q -> settledCount q
  ModeSelection.ChooseBetween cb -> Just (ChooseBetween.most cb)
  ModeSelection.ChooseBetweenWithRepeats cb -> Just (ChooseBetween.most cb)
  ModeSelection.ChooseInstead ci -> max <$> mostOf (ChooseInstead.ordinary ci) <*> mostOf (ChooseInstead.instead ci)
  ModeSelection.ChooseUpTo _ -> Nothing
  ModeSelection.ChooseOptionally inner -> mostOf inner
  ModeSelection.ChooseExactlyAtRandom n -> Just n
  ModeSelection.ChoosePawprints cp -> fmap (+ ChoosePawprints.uncounted cp) (settledCount (ChoosePawprints.most cp))

-- CR 700.2d: does this instruction print "You may choose the same mode more than
-- once"?
allowsRepeatsIn :: ModeSelection.ModeSelection -> Bool
allowsRepeatsIn selection = case selection of
  ModeSelection.ChooseExactly _ -> False
  ModeSelection.ChooseExactlyWithRepeats _ -> True
  ModeSelection.ChooseBetween {} -> False
  ModeSelection.ChooseBetweenWithRepeats {} -> True
  ModeSelection.ChooseInstead ci -> allowsRepeatsIn (ChooseInstead.ordinary ci) || allowsRepeatsIn (ChooseInstead.instead ci)
  ModeSelection.ChooseUpTo _ -> False
  ModeSelection.ChooseOptionally inner -> allowsRepeatsIn inner
  ModeSelection.ChooseExactlyAtRandom _ -> False
  ModeSelection.ChoosePawprints cp -> ChoosePawprints.repeats cp

-- Every size a selection satisfying the printed instruction may have, ascending.
-- `ceiling_` stands in for a most the instruction does not fix (mostOf), and is
-- never below the sizes that can matter: the legal modes, or the printed ones.
selectionSizes :: Natural.Type.Natural -> ModeSelection.ModeSelection -> [Natural.Type.Natural]
selectionSizes ceiling_ selection = case selection of
  ModeSelection.ChooseInstead ci -> Set.toAscList (Set.fromList (selectionSizes ceiling_ (ChooseInstead.ordinary ci) <> selectionSizes ceiling_ (ChooseInstead.instead ci)))
  ModeSelection.ChooseOptionally inner -> Set.toAscList (Set.insert 0 (Set.fromList (selectionSizes ceiling_ inner)))
  _ -> [leastOf selection .. Maybe.fromMaybe ceiling_ (mostOf selection)]

-- CR 601.4: the instruction an unsettled ChooseInstead stands for once its
-- condition can be read, `holds` reading it, and the size, range or budget an
-- unsettled ChooseExactlyWithRepeats, ChooseUpTo or ChoosePawprints stands for
-- once its number can be, `counting` answering Nothing while it cannot. Until
-- then, every other function here reads a ChooseInstead as EITHER instruction, a
-- ChooseUpTo or ChoosePawprints as having no ceiling and a
-- ChooseExactlyWithRepeats as fixing no size: the announcement is judged once
-- the choices it depends on are made (Parun.Engine.Cast).
settle :: (Condition.Condition -> Bool) -> (Quantity.Quantity -> Maybe Natural.Type.Natural) -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection
settle holds counting selection = case selection of
  ModeSelection.ChooseInstead ci -> case ChooseInstead.condition ci of
    Just condition -> settle holds counting (if holds condition then ChooseInstead.instead ci else ChooseInstead.ordinary ci)
    Nothing -> ModeSelection.ChooseInstead (fmap (settle holds counting) ci)
  ModeSelection.ChooseOptionally inner -> ModeSelection.ChooseOptionally (settle holds counting inner)
  _ -> settleCounts counting selection

-- CR 601.2b: settle's numbers alone, a ChooseInstead still standing for either
-- instruction.
settleCounts :: (Quantity.Quantity -> Maybe Natural.Type.Natural) -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection
settleCounts counting selection = case selection of
  ModeSelection.ChooseInstead ci -> ModeSelection.ChooseInstead (fmap (settleCounts counting) ci)
  ModeSelection.ChooseExactlyWithRepeats q -> maybe selection (ModeSelection.ChooseExactlyWithRepeats . Quantity.Literal . toInteger) (counting q)
  ModeSelection.ChooseUpTo q -> maybe selection (\most -> ModeSelection.ChooseBetween ChooseBetween.MkChooseBetween {ChooseBetween.least = 0, ChooseBetween.most = most}) (counting q)
  ModeSelection.ChoosePawprints cp -> maybe selection (\most -> ModeSelection.ChoosePawprints cp {ChoosePawprints.most = Quantity.Literal (toInteger most)}) (counting (ChoosePawprints.most cp))
  ModeSelection.ChooseOptionally inner -> ModeSelection.ChooseOptionally (settleCounts counting inner)
  ModeSelection.ChooseExactly _ -> selection
  ModeSelection.ChooseBetween _ -> selection
  ModeSelection.ChooseBetweenWithRepeats _ -> selection
  ModeSelection.ChooseExactlyAtRandom _ -> selection

-- CR 702.120a: the instruction narrowed to the fewest modes it admits. Every
-- escalate card prints a range; any other instruction is left as it is.
fewest :: ModeSelection.ModeSelection -> ModeSelection.ModeSelection
fewest selection = case selection of
  ModeSelection.ChooseBetween range -> ModeSelection.ChooseExactly (ChooseBetween.least range)
  ModeSelection.ChooseInstead ci -> ModeSelection.ChooseInstead (fmap fewest ci)
  _ -> selection

-- CR 601.4: does this instruction still wait on what is announced after the
-- modes, or on a number to be computed (settle)?
unsettled :: ModeSelection.ModeSelection -> Bool
unsettled selection = case selection of
  ModeSelection.ChooseInstead ci -> Maybe.isJust (ChooseInstead.condition ci) || Foldable.any unsettled ci
  ModeSelection.ChooseExactlyWithRepeats q -> Maybe.isNothing (settledCount q)
  ModeSelection.ChooseUpTo q -> Maybe.isNothing (settledCount q)
  ModeSelection.ChooseOptionally inner -> unsettled inner
  ModeSelection.ChooseExactly _ -> False
  ModeSelection.ChooseBetween _ -> False
  ModeSelection.ChooseBetweenWithRepeats _ -> False
  ModeSelection.ChooseExactlyAtRandom _ -> False
  ModeSelection.ChoosePawprints cp -> Maybe.isNothing (settledCount (ChoosePawprints.most cp))

-- CR 601.4: an unsettled instruction narrowed to the one size these answers
-- have, where they agree on one; any other instruction is left as it is.
narrowedTo :: [Seq.Seq ModeIndex.ModeIndex] -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection
narrowedTo answers selection = case ListUtils.nubOrd (fmap Natural.length answers) of
  [n]
    | unsettled selection ->
        if allowsRepeatsIn selection
          then ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal (toInteger n))
          else ModeSelection.ChooseExactly n
  _ -> selection

-- CR 601.2b: the X's that choosing these modes leaves its caster, where "Choose
-- X" makes X their number and so the modes chosen before it all that fix it.
-- Nothing where any X may still be named, as by a caster following an
-- instruction that reads none in its place.
announcedXs :: ModeSelection.ModeSelection -> Seq.Seq ModeIndex.ModeIndex -> Maybe [Natural.Type.Natural]
announcedXs selection chosen = case selection of
  ModeSelection.ChooseExactlyWithRepeats (Quantity.InSlot slot) | slot == Binding.variableX -> Just [Natural.length chosen]
  ModeSelection.ChooseExactlyWithRepeats (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.InSlot slot) (Quantity.Literal more))))
    | slot == Binding.variableX -> Just (filter ((== toInteger (Natural.length chosen)) . (+ more) . toInteger) [0 .. Natural.length chosen])
  ModeSelection.ChooseInstead ci
    | Maybe.isNothing (ChooseInstead.condition ci) ->
        fmap (ListUtils.nubOrd . Foldable.concat) . traverse (\each -> announcedXs each chosen) $
          filter (\each -> selectionSatisfiedBy (Set.fromList (Foldable.toList chosen)) each chosen) (Foldable.toList ci)
  _ -> Nothing

-- CR 700.2a/700.2b: does this settled instruction draw its modes at random rather
-- than ask for them ("choose one at random")?
drawsModes :: ModeSelection.ModeSelection -> Bool
drawsModes selection = case selection of
  ModeSelection.ChooseExactlyAtRandom _ -> True
  ModeSelection.ChooseInstead ci -> Maybe.isNothing (ChooseInstead.condition ci) && Foldable.all drawsModes ci
  _ -> False

-- CR 700.2: this instruction, or another the chooser may follow in its place.
orInstead :: ModeSelection.ModeSelection -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection
orInstead ordinary instead
  | ordinary == instead = ordinary
  | otherwise = ModeSelection.ChooseInstead ChooseInstead.MkChooseInstead {ChooseInstead.condition = Nothing, ChooseInstead.ordinary = ordinary, ChooseInstead.instead = instead}

-- CR 700.2: the instruction where its chooser may choose one or more of the
-- `count` modes printed instead, none twice (Far Out). A draw stays a draw, of
-- a number the player picks (its ruling of 2022-10-07).
orOneOrMore :: Natural.Type.Natural -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection
orOneOrMore count selection = case selection of
  ModeSelection.ChooseInstead ci -> ModeSelection.ChooseInstead (fmap (orOneOrMore count) ci)
  ModeSelection.ChooseExactlyAtRandom n -> Foldable.foldl' orInstead selection (fmap ModeSelection.ChooseExactlyAtRandom (filter (/= n) [1 .. count]))
  _ -> orInstead selection (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 count))

-- CR 700.2: the instruction where its chooser may choose `more` modes past the
-- most it allows, of the `count` printed unless one may be chosen twice (Your
-- Wish Is My Command and its rulings of 2024-11-08). A pawprint selection's are
-- past its budget, whatever their worth (CR 700.2i).
withAdditional :: Natural.Type.Natural -> Natural.Type.Natural -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection
withAdditional more count selection =
  let raised most = max most (min count (most + more))
      plus k quantity = case quantity of
        Quantity.Literal n -> Quantity.Literal (n + toInteger k)
        _ -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus quantity (Quantity.Literal (toInteger k))))
      upTo least most = if least == most then ModeSelection.ChooseExactly least else ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween least most)
   in case selection of
        _ | more == 0 -> selection
        ModeSelection.ChooseExactly n -> upTo n (raised n)
        ModeSelection.ChooseExactlyWithRepeats q -> Foldable.foldl' orInstead selection (fmap (\k -> ModeSelection.ChooseExactlyWithRepeats (plus k q)) [1 .. more])
        ModeSelection.ChooseBetween range -> ModeSelection.ChooseBetween range {ChooseBetween.most = raised (ChooseBetween.most range)}
        ModeSelection.ChooseBetweenWithRepeats range -> ModeSelection.ChooseBetweenWithRepeats range {ChooseBetween.most = ChooseBetween.most range + more}
        ModeSelection.ChooseInstead ci -> ModeSelection.ChooseInstead (fmap (withAdditional more count) ci)
        ModeSelection.ChooseUpTo q -> ModeSelection.ChooseUpTo (plus more q)
        ModeSelection.ChooseOptionally inner -> ModeSelection.ChooseOptionally (withAdditional more count inner)
        ModeSelection.ChooseExactlyAtRandom n -> Foldable.foldl' orInstead selection (fmap ModeSelection.ChooseExactlyAtRandom (filter (> n) [1 .. raised n]))
        ModeSelection.ChoosePawprints cp -> ModeSelection.ChoosePawprints cp {ChoosePawprints.uncounted = ChoosePawprints.uncounted cp + more}

allowsRepeats :: Modal.Modal card ability -> Bool
allowsRepeats = allowsRepeatsIn . Modal.selection

-- CR 700.2a/700.2b: the selection a player has NO choice about, if there is one.
--
-- Under CR 700.2d's default a selection is forced when the legal modes are as
-- many as it demands or fewer. FEWER is included so the caller's own legality
-- check rejects the whole announcement (CR 601.2e/603.3c) rather than this
-- function inventing a selection. A RANGE is measured against its FLOOR.
--
-- Under the repeats exception one legal mode leaves only "that mode, n times"
-- when the instruction fixes n, and no legal mode leaves nothing.
forcedSelection :: Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> Maybe (Seq.Seq ModeIndex.ModeIndex)
forcedSelection legal selection
  -- Forced only where both instructions force the same answer.
  | ModeSelection.ChooseInstead ci <- selection =
      let ordinary = forcedSelection legal (ChooseInstead.ordinary ci)
       in if ordinary == forcedSelection legal (ChooseInstead.instead ci) then ordinary else Nothing
  -- Forced to none only where the wrapped instruction admits nothing else:
  -- otherwise declining and choosing are both answers.
  | ModeSelection.ChooseOptionally inner <- selection =
      if Foldable.all Seq.null (selections legal inner) then Just Seq.empty else Nothing
  -- "Choose zero" names nothing whatever is legal. No printing says it; the arm
  -- is here so the two below may assume a positive ceiling.
  | mostOf selection == Just 0 = Just Seq.empty
  | allowsRepeatsIn selection = case Set.toAscList legal of
      [] -> Just Seq.empty
      [only] | Just most <- mostOf selection, leastOf selection == most -> Just (Seq.replicate (Natural.toIntSaturating most) only)
      _ -> Nothing
  | Natural.length legal <= leastOf selection = Just (Seq.fromList (Set.toAscList legal))
  | otherwise = Nothing

-- CR 700.2a: is there ANY selection satisfying this instruction, given which
-- modes are legal? Under CR 700.2d's exception a single legal mode satisfies
-- "choose three". A range asks it of its FLOOR.
selectionPossible :: Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> Bool
selectionPossible legal selection
  | ModeSelection.ChooseInstead ci <- selection = selectionPossible legal (ChooseInstead.ordinary ci) || selectionPossible legal (ChooseInstead.instead ci)
  -- Declining is always an answer.
  | ModeSelection.ChooseOptionally _ <- selection = True
  | mostOf selection == Just 0 = True
  -- An exact total may be out of reach of the legal modes' worths.
  | leastWorth selection > 0 = not (Foldable.null (selections legal selection))
  | allowsRepeatsIn selection = leastOf selection == 0 || not (Set.null legal)
  | otherwise = Natural.length legal >= leastOf selection

-- CR 601.2b/700.2: the reject-not-repair gate an announcement passes before it
-- stamps anything.
selectionSatisfiedBy :: Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> Seq.Seq ModeIndex.ModeIndex -> Bool
selectionSatisfiedBy legal selection chosen = case selection of
  ModeSelection.ChooseInstead ci -> selectionSatisfiedBy legal (ChooseInstead.ordinary ci) chosen || selectionSatisfiedBy legal (ChooseInstead.instead ci) chosen
  ModeSelection.ChooseOptionally inner -> Seq.null chosen || selectionSatisfiedBy legal inner chosen
  _ ->
    let distinct = Set.fromList (Foldable.toList chosen)
        size = Natural.length chosen
     in size >= leastOf selection
          && Foldable.all (size <=) (mostOf selection)
          && Set.isSubsetOf distinct legal
          && (allowsRepeatsIn selection || Set.size distinct == Seq.length chosen)
          && withinPawprints selection chosen

-- CR 700.2i: do these modes' pawprints total no more than the budget, or all of
-- it where they must (ChoosePawprints.exact), any while it is unsettled, leaving
-- out as many as it does not count (ChoosePawprints.uncounted)? Always for any
-- other selection. A mode with no listed weight is not printed, so never fits.
withinPawprints :: ModeSelection.ModeSelection -> Seq.Seq ModeIndex.ModeIndex -> Bool
withinPawprints selection chosen = case selection of
  ModeSelection.ChoosePawprints cp ->
    let fits weights budget = Foldable.any (if ChoosePawprints.exact cp then (== budget) else (<= budget)) (totals (ChoosePawprints.uncounted cp) (Foldable.toList weights))
        -- What the modes total, leaving out up to `spare` of them.
        totals spare weights = case weights of
          [] -> [0]
          weight : rest -> fmap (+ weight) (totals spare rest) <> (if spare > 0 then totals (spare - 1) rest else [])
     in maybe False (\weights -> Foldable.all (fits weights) (settledCount (ChoosePawprints.most cp))) (traverse (pawprintsOf selection) chosen)
  ModeSelection.ChooseOptionally inner -> withinPawprints inner chosen
  _ -> True

-- CR 107.18: how many pawprints a pawprint selection lists for this mode;
-- Nothing for any other selection, or a mode it does not list.
pawprintsOf :: ModeSelection.ModeSelection -> ModeIndex.ModeIndex -> Maybe Natural.Type.Natural
pawprintsOf selection idx = case selection of
  ModeSelection.ChoosePawprints cp -> Seq.lookup (Natural.toIntSaturating (ModeIndex.unwrap idx)) (ChoosePawprints.pawprints cp)
  ModeSelection.ChooseOptionally inner -> pawprintsOf inner idx
  ModeSelection.ChooseInstead ci -> Foldable.asum (fmap (\each -> pawprintsOf each idx) (Foldable.toList ci))
  _ -> Nothing

-- CR 700.2: every answer selectionSatisfiedBy accepts over `legal`, each in
-- printed order, an unsettled count going no higher than the number of legal
-- modes. Exponential in the mode count, or in a pawprint selection's budget;
-- printings keep both small.
selections :: Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> [Seq.Seq ModeIndex.ModeIndex]
selections legal selection = case selection of
  ModeSelection.ChooseInstead ci -> ListUtils.nubOrd (selections legal (ChooseInstead.ordinary ci) <> selections legal (ChooseInstead.instead ci))
  ModeSelection.ChooseOptionally inner -> ListUtils.nubOrd (Seq.empty : selections legal inner)
  _ ->
    let choose :: Natural.Type.Natural -> [ModeIndex.ModeIndex] -> [[ModeIndex.ModeIndex]]
        choose n pool
          | n == 0 = [[]]
          | otherwise = case pool of
              [] -> []
              m : rest -> fmap (m :) (choose (n - 1) (if allowsRepeatsIn selection then pool else rest)) <> choose n rest
     in filter
          (withinPawprints selection)
          ( do
              n <- selectionSizes (Natural.length legal) selection
              picked <- choose n (Set.toAscList legal)
              pure (Seq.fromList picked)
          )

modeCount :: Modal.Modal card ability -> Natural.Type.Natural
modeCount = Natural.length . Modal.modes

-- | CR 700.2: is this modal: two or more modes, in a bulleted list? A mana
-- ability's "Add {W} or {U}" is two modes without being modal, but never
-- reaches a mode choice (CR 605.3b).
isModal :: Modal.Modal card ability -> Bool
isModal modal = modeCount modal >= 2 && Modal.listing modal /= ModeListing.Unlisted

-- | CR 700.2: this payload with its instruction changed, given how many modes it
-- prints, where an effect may change it.
changingSelection :: (Natural.Type.Natural -> ModeSelection.ModeSelection -> ModeSelection.ModeSelection) -> Modal.Modal card ability -> Modal.Modal card ability
changingSelection change modal
  | modeCount modal >= 2 && Modal.listing modal == ModeListing.Bulleted = modal {Modal.selection = change (modeCount modal) (Modal.selection modal)}
  | otherwise = modal

-- | CR 700.17. Only a modal spell or ability has modes to choose.
facesDilemma :: Seq.Seq ModeIndex.ModeIndex -> Modal.Modal card ability -> Bool
facesDilemma chosen modal = isModal modal && not (Seq.null chosen)
