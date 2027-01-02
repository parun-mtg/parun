{-# LANGUAGE Safe #-}

-- Resolving a spell or ability (CR 608). Callers import Resolve.Effect and
-- Resolve.Slots under the same Resolve alias.
module Parun.Engine.Resolve where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Bank as Bank
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.IfTaken as IfTaken.Engine
import qualified Parun.Engine.InstructionLimit as InstructionLimit
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.PlayerDesignation as PlayerDesignation
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Arms.Damage as Arms.Damage
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Effect as Resolve.Effect
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Restart as Restart
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AnnouncedBranches as AnnouncedBranches
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenAhead as ChosenAhead
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Feasibility as Feasibility
import qualified Parun.Types.Foreseen as Foreseen
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.History as History
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.IllegalTarget as IllegalTarget
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.WhenSpent as WhenSpent
import qualified Parun.Types.Zone as Zone

-- CR 603.7: the delayed abilities an effect list ARMS, by name, an AddMana's
-- spend trigger among them (CR 106.6). An arm carrying its own ability names
-- nothing the card declares.
armedAbilities :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Set.Set AbilityName.AbilityName
armedAbilities effects =
  let named effect = case effect of
        Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger name _ _ Nothing _) -> Just name
        Effect.AddMana addition -> fmap WhenSpent.ability (ManaAddition.whenSpent addition)
        Effect.Firebend addition -> fmap WhenSpent.ability (ManaAddition.whenSpent addition)
        _ -> Nothing
   in Set.fromList (Maybe.mapMaybe named effects)

-- CR 603.7: armedAbilities narrowed to the arms gated to a later turn of the
-- arming controller's own.
onsetGatedAbilities :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Set.Set AbilityName.AbilityName
onsetGatedAbilities effects =
  let named effect = case effect of
        Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger name onset _ Nothing _)
          | namesOwnTurn onset -> Just name
        _ -> Nothing
   in Set.fromList (Maybe.mapMaybe named effects)

namesOwnTurn :: Onset.Onset -> Bool
namesOwnTurn onset = case onset of
  Onset.Immediately -> False
  Onset.FromNextTurnOf ref -> ref == Just (PlayerRef.Relative PlayerRelation.You)
  Onset.FromThatExtraTurn -> True
  Onset.FromThatCombatPhase _ -> False

-- The write half of the dataflow lint.
definedSlots :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Set.Set SlotName.SlotName
definedSlots = foldMap Slots.boundSlots

-- definedSlots' other half: the slot payGateAdmits binds for a CR 118.12 gate.
-- A mode stating no gate binds nothing, so the dataflow lint catches a card
-- reading the name without one.
gateDefinedSlots :: Mode.Mode card ability -> Set.Set SlotName.SlotName
gateDefinedSlots mode
  | Foldable.any (Maybe.isJust . Clause.payGate) (Mode.clauses mode) = Set.singleton Binding.gatePlayers
  | otherwise = Set.empty

-- The same for CR 603.5's "may": the seats that took it (exercises).
mayDefinedSlots :: Mode.Mode card ability -> Set.Set SlotName.SlotName
mayDefinedSlots mode =
  let isOptional o = case o of
        Optionality.Mandatory -> False
        Optionality.Optional _ _ -> True
   in if Foldable.any (isOptional . Clause.optionality) (Mode.clauses mode)
        then Set.singleton Binding.mayPlayers
        else Set.empty

-- The same for CR 608.2d's either-or: the seats whose announced branch is being
-- performed (chosenBranch, villainousPass), and the member a per-member one is
-- considering.
orElseDefinedSlots :: Mode.Mode card ability -> Set.Set SlotName.SlotName
orElseDefinedSlots = foldMap (foldMap (Set.insert Binding.facingPlayers . foldMap (Set.singleton . OrElseLoop.slot) . OrElse.forEach) . Clause.orElse) . Mode.clauses

-- CR 700.2d: run ONE chosen instance's clauses with its own namespace for the
-- slots its mode DEFINES mid-resolution. Those are written under the name the
-- card PRINTS, so a mode chosen twice would have its second write land on the
-- first's key.
--
-- A SWAP around the instance rather than a rename at each write, because some
-- readers of a defined slot go to the live bindings by the printed name, not
-- through Modal.instanceView (data/scenarios/modal's "the second copy of a mode
-- whose target is gone").
--
-- The instance's own writes must win over the stash (Map.union's left bias):
-- occurrence 0's instanceSlot name IS the printed one.
withDefinedSlots :: ObjectId.ObjectId -> ModeInstance.ModeInstance -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game a -> Game.Type.Game a
withDefinedSlots holder mi mode action =
  let defined = definedSlots (Foldable.toList (Mode.allEffects mode))
   in if Set.null defined
        then action
        else do
          outer <- State.state (takeBindings holder defined)
          result <- action
          inner <- State.state (takeBindings holder defined)
          State.modify' (putBindings holder (Map.union (Map.mapKeys (Modal.instanceSlot mi) inner) outer))
          pure result

-- Lift `names` off `holder`'s bindings, answering what was under them; nothing
-- for a holder that has ceased.
takeBindings :: ObjectId.ObjectId -> Set.Set SlotName.SlotName -> GameState.GameState -> (Map.Map SlotName.SlotName Binding.Type.Binding, GameState.GameState)
takeBindings holder names gs =
  let taken = maybe Map.empty (flip Map.restrictKeys names . Object.bindings) (Game.lookupObject holder gs)
      put obj = obj {Object.bindings = Map.withoutKeys (Object.bindings obj) names}
   in (taken, gs {GameState.objects = Map.adjust put holder (GameState.objects gs)})

-- takeBindings' inverse, preferring `bindings` to whatever shares a key.
putBindings :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> GameState.GameState -> GameState.GameState
putBindings holder bindings gs =
  let put obj = obj {Object.bindings = Map.union bindings (Object.bindings obj)}
   in gs {GameState.objects = Map.adjust put holder (GameState.objects gs)}

-- | The mode at this index of what a player chooses modes for: as it resolves
-- (`resolvingMode`) or, for a spell whose modes are not yet chosen, as its face
-- prints it.
offeredMode :: ObjectId.ObjectId -> ModeIndex.ModeIndex -> GameState.GameState -> Maybe (Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
offeredMode oid idx gs = Monad.mplus (resolvingMode oid idx gs) (Projection.spellFaceOf oid gs >>= Modal.modeAtIndex idx . Face.spell)

-- | The mode at this index of what resolves, as it reads now.
resolvingMode :: ObjectId.ObjectId -> ModeIndex.ModeIndex -> GameState.GameState -> Maybe (Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
resolvingMode oid idx gs =
  let spell =
        Maybe.listToMaybe
          (fmap snd (filter (\(mi, _) -> ModeInstance.index mi == idx) (Slots.modesOf oid gs)))
   in case fmap Object.source (Game.lookupObject oid gs) of
        Just (Source.OfAbility src) -> Modal.resolvingModeAt idx (ActivatedAbility.modal (ActivatedAbilitySource.ability src))
        Just (Source.OfTrigger src) -> Modal.resolvingModeAt idx (TriggeredAbility.modal (TriggeredAbilitySource.ability src))
        Just (Source.OfInherentTrigger src) -> Modal.resolvingModeAt idx (TriggeredAbility.modal (InherentTriggerSource.ability src))
        Just (Source.OfCard _) -> spell
        Just (Source.OfSpellCopy _) -> spell
        Just (Source.OfCardCopy _) -> spell
        Just (Source.OfMeld _) -> Nothing
        Just (Source.OfMerge _) -> Nothing
        Just (Source.OfToken _) -> Nothing
        Just (Source.OfEmblem _) -> Nothing
        Nothing -> Nothing

-- CR 405.4: who controls a SPELL on the stack, for CR 608.2b's legality and the
-- effects' execution alike. Read THROUGH the projection, since layer 2 can
-- override the caster (CR 613.1b, 109.4).
spellController :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> PlayerId.PlayerId
spellController obj oid gs = Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf oid gs)

-- CR 608.1: the resolution of the spell or ability `oid` as the log marks it,
-- beginning on this board; Nothing for what never is on the stack. Every seat
-- reads the mark, so it leaves out a source some are not shown.
resolutionOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Resolving.Resolving
resolutionOf oid gs = do
  obj <- Game.lookupObject oid gs
  let spell = Just (StackObjectKind.Spell, Nothing, spellController obj oid gs)
  (kind, source, controller) <- case Object.source obj of
    Source.OfCard _ -> spell
    Source.OfSpellCopy _ -> spell
    Source.OfCardCopy _ -> spell
    Source.OfAbility src -> Just (StackObjectKind.ActivatedAbility, Just (ActivatedAbilitySource.source src), Object.owner obj)
    Source.OfTrigger src -> Just (StackObjectKind.TriggeredAbility, TriggeredAbilitySource.source src <$ Monad.guard (Maybe.isNothing (TriggeredAbilitySource.audience src)), Object.owner obj)
    Source.OfInherentTrigger _ -> Just (StackObjectKind.TriggeredAbility, Nothing, Object.owner obj)
    Source.OfMeld _ -> Nothing
    Source.OfMerge _ -> Nothing
    Source.OfToken _ -> Nothing
    Source.OfEmblem _ -> Nothing
  pure Resolving.MkResolving {Resolving.moment = ResolutionMoment.Begins, Resolving.object = oid, Resolving.kind = kind, Resolving.source = source, Resolving.controller = controller}

-- CR 608.2a / 608.2b: log why `oid`, still on the stack, does not resolve.
noteUnresolved :: ResolutionMoment.ResolutionMoment -> ObjectId.ObjectId -> Game.Type.Game ()
noteUnresolved moment oid =
  State.gets (resolutionOf oid) >>= Foldable.traverse_ (noteResolving moment)

-- CR 608: log this moment of a resolution. The record is forced, since the log
-- keeps it and it is read off a board.
noteResolving :: ResolutionMoment.ResolutionMoment -> Resolving.Resolving -> Game.Type.Game ()
noteResolving moment record =
  let marked = record {Resolving.moment = moment}
   in seq marked (State.modify' (Event.recordEvent (GameEvent.Resolving marked)))

-- CR 608.2b: are ALL of this spell's targets illegal? Reserved slots are not
-- targets and are vacuously legal.
--
-- A spell that became a copy of a card announced nothing (CR 707.2,
-- Object.unannounced), so each slot whose text fixes a count and that
-- CR 707.10c's re-choice left empty has no legal target (Transcantation's
-- ruling). Only then: a slot CR 601.2c let the caster skip is no target at all
-- (data/scenarios/copy's "a Transcantated spell left with no target").
targetsAllIllegal :: ObjectId.ObjectId -> GameState.GameState -> Bool
targetsAllIllegal oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> case Projection.spellFaceOf oid gs of
    Nothing -> False
    Just face ->
      let slots = Slots.targetSlotsOf obj oid gs face
          chosen = Binding.targetsOf (Object.bindings obj)
          legalSlot slot recipients = case Map.lookup slot slots of
            Nothing -> recipients
            Just targetSlot -> Target.stillLegalAmong (Slots.resolvingKind oid gs) Nothing (Slots.resolvingRequirements oid gs) (Just (spellController obj oid gs)) (Object.bindings obj) (Game.acquisitionOf oid gs) oid targetSlot recipients gs
          legal = Map.mapWithKey legalSlot chosen
          unaimed = if Object.unannounced obj then Map.withoutKeys (Set.empty <$ Map.mapMaybe Target.fixedCount slots) (Map.keysSet chosen) else Map.empty
       in fizzles slots (Map.union legal unaimed)

-- CR 608.2b: given each slot's still-legal targets, are ALL of them illegal?
-- Measured on the slots FILLED rather than declared (CR 115.6), leaving out
-- reserved bindings and a slot whose card says it still resolves (CR 101.1).
--
-- Unprinted: a StillResolves slot beside another target slot, or on a spell.
-- Beside a Removes slot whose target became illegal, this would remove an
-- ability whose rider's own target is still legal. Parun.AbilitySlotLintSpec's
-- "CR 608.2b no card writes a still-resolves target slot on a spell or beside
-- another target slot" keeps it out of card data.
fizzles :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool
fizzles slots legal =
  let counts targetSlot = case TargetSlot.illegal targetSlot of
        IllegalTarget.Removes -> True
        IllegalTarget.StillResolves -> False
      targeted = Map.restrictKeys legal (Map.keysSet (Map.filter counts slots))
   in not (Map.null targeted) && Foldable.all Set.null (Map.elems targeted)

-- CR 608.2: re-validate every filled slot (CR 608.2b), run the effects in
-- order, and move the spell off the stack (CR 608.2n).
--
-- The bindings are re-read before EACH effect (CR 608.2c), so a slot DEFINED
-- mid-resolution is visible to a later one; target legality stays fixed at the
-- start.
resolveSpellWith :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> Game.Type.Game ()
resolveSpellWith runSubgame oid = do
  gs <- State.get
  case Game.lookupObject oid gs of
    Nothing -> pure ()
    Just obj -> case Projection.spellFaceOf oid gs of
      Nothing -> pure ()
      Just face ->
        let chosenSelection = Binding.modesOf (Object.bindings obj)
            slots = Slots.targetSlotsOf obj oid gs face
            -- CR 700.2d: the slots the MODES own, the spliced text's among them
            -- (CR 702.47d): `slots` minus CR 303.4a's enchant slot. No test
            -- observes the spliced half.
            modeOwnedSlots = Map.union (Modal.modesTargetSlots chosenSelection (Face.spell face)) (Game.splicedTargetSlots obj gs)
            legalSlot slot recipients = case Map.lookup slot slots of
              -- A slot declaring no target is a RESERVED binding, never
              -- illegal; CR 702.26b still applies to it. No test observes this
              -- arm, only resolveModesWith's twin.
              Nothing -> Phasing.existing gs recipients
              -- Per RECIPIENT and not per slot (CR 608.2b).
              Just targetSlot -> Target.stillLegalAmong (Slots.resolvingKind oid gs) Nothing (Slots.resolvingRequirements oid gs) (Just (spellController obj oid gs)) (Object.bindings obj) (Game.acquisitionOf oid gs) oid targetSlot recipients gs
         in if targetsAllIllegal oid gs
              then do
                noteUnresolved ResolutionMoment.NoLegalTarget oid
                Event.changeZone (Resolve.Effect.settleWith runSubgame) oid Zone.Graveyard
              else do
                let effectController = spellController obj oid gs
                -- CR 702.174j: the gift comes before the card's other text. No
                -- printing observes its place ahead of ascend.
                giftOnSpellResolution runSubgame oid effectController
                -- CR 702.131a, ahead of the modes: ascend is printed above the
                -- card's other text, which may read the mark (CR 608.2c).
                PlayerDesignation.ascendOnSpellResolution oid effectController
                Foldable.for_ (Slots.modesOf oid gs) $ \(mi, mode) -> withDefinedSlots oid mi mode $ do
                  let idx = ModeInstance.index mi
                      indexedClauses = zip (fmap ClauseIndex.MkClauseIndex [0 ..]) (Foldable.toList (Mode.clauses mode))
                      applyOne began eff = instructed $ do
                        bindingsNow <- State.gets (liveBindings obj oid)
                        let chosenNow = Binding.targetsOf bindingsNow
                            legalNow = Map.mapWithKey legalSlot chosenNow
                        Resolve.Effect.applyEffectAsOf
                          began
                          runSubgame
                          (Resolution.ofSource oid effectController (Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) legalNow))
                          (Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) chosenNow)
                          eff
                      -- CR 701.55d's per-player limb, for villainousPass.
                      -- Everything it reads is re-read HERE, since a later
                      -- chooser's limb runs against the board an earlier
                      -- chooser's left.
                      performLimb limbIdx facing (answers, ran) = case lookup limbIdx indexedClauses of
                        Nothing -> pure (answers, ran)
                        Just limb -> do
                          gateBindings <- State.gets (liveBindings obj oid)
                          let instanceView :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
                              instanceView = Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode)
                              legalHere = instanceView (Map.mapWithKey legalSlot (Binding.targetsOf gateBindings))
                              boundHere = Map.keysSet (instanceView (Set.empty <$ Map.filter (/= Binding.unfilled) gateBindings))
                          gated <- gateHolds effectController oid oid (instanceView (gateTargets slots legalSlot gateBindings)) gateBindings limb
                          let act = asCostWhenNamed indexedClauses limbIdx (Common.applyClause (Resolve.Effect.settleWith runSubgame) oid oid applyOne limb)
                          before <- State.get
                          (_, _, admitted, answers2) <-
                            if gated
                              then
                                mayAndGate
                                  limb
                                  (exercises (namedByCouldnt indexedClauses limbIdx) (IfTaken.Engine.namedAsCost indexedClauses limbIdx) (Resolution.ofSource oid effectController legalHere) idx limbIdx boundHere (Just facing) Set.empty Seq.empty limb)
                                  Seq.empty
                                  (payGateAdmits runSubgame oid oid effectController idx limbIdx (instanceView . Map.mapWithKey legalSlot . Binding.targetsOf . liveBindings obj oid) (Just facing) Set.empty answers act limb)
                                  answers
                              else pure (False, Seq.empty, False, answers)
                          Monad.when (admitted && not (clauseRunsWithOffer limb)) act
                          after <- State.get
                          pure (answers2, recordTaken (namedByCouldnt indexedClauses limbIdx && Common.asksForNone (Resolution.ofSource oid effectController legalHere) before limb) limb admitted before after limbIdx ran)
                  -- CR 608.2e: each gate is asked once per clause. The fold
                  -- carries this mode INSTANCE's CR 118.12 answers and the
                  -- clauses whose instructions ran, since a mode chosen twice
                  -- makes its offer twice (CR 700.2d).
                  foldActions_
                    (Resolve.Effect.settleWith runSubgame)
                    ( \(answers, picked, ran) (cIdx, clause) -> Restart.from $ do
                        -- CR 118.12's "If you do" first, so no later gate
                        -- raises a prompt whose answer cannot matter.
                        let hangs = IfTaken.Engine.holds ran clause
                        -- CR 701.46a's printed "if" next, against the LIVE
                        -- bindings (CR 608.2c), which hold the slots an earlier
                        -- clause DEFINED. No test observes that here.
                        gateBindings <- State.gets (liveBindings obj oid)
                        gated <- if hangs then gateHolds effectController oid oid (Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) (gateTargets slots legalSlot gateBindings)) gateBindings clause else pure False
                        -- CR 603.5 / 608.2d: then the printed "may", against
                        -- the SAME live bindings, so a clause whose every read
                        -- is dead is not asked about.
                        let legalNowForMay = Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) (Map.mapWithKey legalSlot (Binding.targetsOf gateBindings))
                            boundNowForMay = Map.keysSet (Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) (Monad.void gateBindings))
                        -- CR 608.2d's "or" BEFORE the "may": Twiddle prints one
                        -- "may" over the pair, so a branch a player did not
                        -- announce has no "may" left to offer.
                        --
                        -- A branch is on offer only if its own printed "if"
                        -- holds (CR 701.46a) and it can be carried out
                        -- (CR 608.2d).
                        let eligible i = case lookup i indexedClauses of
                              Nothing -> pure False
                              Just sibling -> do
                                held <- gateHolds effectController oid oid (Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) (gateTargets slots legalSlot gateBindings)) gateBindings sibling
                                State.gets (\gsNow -> held && not (Common.clauseIsImpossible Feasibility.AsOption (Resolution.ofSource oid effectController legalNowForMay) gsNow sibling))
                        -- CR 701.55d, ahead of the ordinary either-or: the
                        -- whole villainous pair happens here, and the sibling's
                        -- own arrival finds it already answered.
                        case facedVillainously picked cIdx clause of
                          Just (orElse, limbs) | gated -> do
                            (answers2, ran2) <- villainousPass (Resolution.ofSource oid effectController legalNowForMay) idx orElse limbs (limbSlots indexedClauses limbs) performLimb (answers, ran)
                            pure (answers2, Map.insert (NonEmpty.head limbs) (AnnouncedBranches.MkAnnouncedBranches False Map.empty Map.empty) picked, ran2)
                          _ -> do
                            (announced, committed, picked2) <- if gated then chosenBranch runSubgame (Resolution.ofSource oid effectController legalNowForMay) idx cIdx eligible (\x -> lookup x indexedClauses) picked clause else pure (Just Set.empty, Set.empty, picked)
                            let branch = maybe True (not . Set.null) announced
                                attempt seats prior (answersIn, ranIn) = do
                                  -- CR 118.12: the "may" and the cost, in
                                  -- printed order (mayAndGate), read against
                                  -- the live bindings (CR 608.2c). Projected
                                  -- into THIS instance's view (CR 700.2d) after
                                  -- legality is decided: after the rename,
                                  -- legality would miss in `slots`.
                                  let act = Replay.replaying (chosenAhead cIdx clause picked2) (asCostWhenNamed indexedClauses cIdx (Common.applyClause (Resolve.Effect.settleWith runSubgame) oid oid applyOne clause))
                                  before <- State.get
                                  (taken, made, admitted, answers2) <-
                                    if branch
                                      then
                                        mayAndGate
                                          clause
                                          (exercises (namedByCouldnt indexedClauses cIdx) (IfTaken.Engine.namedAsCost indexedClauses cIdx) (Resolution.ofSource oid effectController legalNowForMay) idx cIdx boundNowForMay seats committed prior clause)
                                          prior
                                          ( payGateAdmits
                                              runSubgame
                                              oid
                                              oid
                                              effectController
                                              idx
                                              cIdx
                                              (Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) . Map.mapWithKey legalSlot . Binding.targetsOf . liveBindings obj oid)
                                              seats
                                              committed
                                              answersIn
                                              act
                                              clause
                                          )
                                          answersIn
                                      else pure (False, prior, False, answersIn)
                                  Monad.when (admitted && not (clauseRunsWithOffer clause)) act
                                  after <- State.get
                                  pure ((answers2, recordTaken (namedByCouldnt indexedClauses cIdx && Common.asksForNone (Resolution.ofSource oid effectController legalNowForMay) before clause) clause admitted before after cIdx ranIn), made, taken)
                            (answers2, ran2) <- mayPass (Resolution.ofSource oid effectController legalNowForMay) announced clause attempt (answers, ran)
                            pure (answers2, picked2, ran2)
                    )
                    (Map.empty, Map.empty, Set.empty)
                    indexedClauses
                firstOfName <- noteResolved oid effectController
                applyEpic oid effectController
                exiled <- applyParadigm (Resolve.Effect.settleWith runSubgame) oid effectController firstOfName
                encoded <- if exiled then pure True else applyCipher (Resolve.Effect.settleWith runSubgame) oid effectController
                Monad.unless encoded (finishSpell (Resolve.Effect.settleWith runSubgame) oid face effectController)

-- CR 702.174b's instant-and-sorcery half: a SPELL ability, performed here since
-- Parun.Engine.Keyword mints none. The keyword and the card types are read off
-- the PROJECTION (CR 613.1f, 613.1d).
--
-- No test observes the type test or the position ahead of the modes
-- (CR 702.174j).
--
-- One gift per PROMISED INSTANCE the spell still HAS (CR 611.3a), a copy's
-- included (CR 707.2). Effect.GiveGift follows once per spell, however many
-- gifts it promised (CR 702.174c).
giftOnSpellResolution :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
giftOnSpellResolution runSubgame oid controller = do
  gs <- State.get
  let object = Game.lookupObject oid gs
      promised = Maybe.fromMaybe Map.empty (Game.currentChoice Chosen.Players oid gs)
      slots = maybe Map.empty (Binding.targetsOf . Object.bindings) object
      gifts = do
        Keyword.Gift something <- Map.keys (Projection.keywordsOf oid gs)
        which <- Projection.keywordInstances (Keyword.Gift something) oid gs
        Monad.guard (Map.member (PlayerChoice.Promised (Keyword.Engine.printedGift something) which) promised)
        pure (something, which)
      give (something, which) = Resolve.Effect.applyEffectWith runSubgame (Resolution.ofSource oid controller slots) slots (Keyword.Engine.giftEffect something which)
  Monad.when (Keyword.Engine.isSpellCard (Projection.cardTypesOf oid gs) && not (Foldable.null gifts)) $ do
    Foldable.for_ gifts give
    Resolve.Effect.applyEffectWith runSubgame (Resolution.ofSource oid controller slots) slots Effect.GiveGift

-- CR 702.50a's two SPELL abilities, performed last but ahead of finishSpell's
-- move. A countered or fizzled spell never reaches this line (CR 702.50b). The
-- keyword is read off the PROJECTION (CR 613.1f).
applyEpic :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
applyEpic oid controller = do
  gs <- State.get
  Monad.when (Keyword.Engine.hasEpic (Map.keysSet (Projection.keywordsOf oid gs))) $ do
    -- CR 702.50a's FIRST ability, as a stored player effect (CR 611.1 / 613.11)
    -- whose "you" is the spell's controller as it resolved (CR 109.5).
    State.modify' $ \g ->
      let (ts, g1) = Game.freshTimestamp g
          active =
            ActivePlayerEffect.MkActivePlayerEffect
              { ActivePlayerEffect.source = oid,
                ActivePlayerEffect.controller = controller,
                ActivePlayerEffect.choices = SourceContext.choicesOf (Game.acquisitionOf oid g) oid g,
                ActivePlayerEffect.timestamp = ts,
                ActivePlayerEffect.began = Bookkeeping.nextEventGroup (GameState.bookkeeping g),
                ActivePlayerEffect.expiry = Expiry.Type.Never,
                ActivePlayerEffect.scope = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
                ActivePlayerEffect.effect = PlayerEffect.CantCastSpells,
                ActivePlayerEffect.ability = Nothing,
                ActivePlayerEffect.slots = Map.empty
              }
       in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.playerEffects = active : StoredEffects.playerEffects (GameState.stored g1)}}
    -- CR 702.50a's SECOND ability. The object is filed in
    -- Snapshots.stackArchive for Effect.CopyStackObject to find once CR 400.7
    -- has deleted this id. Its copiable snapshot is without epic, so the copy
    -- arms no second copier. The object's own bindings ride along, and with
    -- them CR 707.10's decisions (Parun.CastSpec's Eternal Dominion cases).
    --
    -- Expiry.Never is what makes the delayed entry repeat: one carrying an
    -- expiry is never spent.
    Foldable.for_ (Game.lookupObject oid gs) $ \obj ->
      let archived = obj {Object.bindings = Binding.setCopy (Keyword.Engine.withoutEpic (Event.copiedSnapshot oid gs)) (Object.bindings obj)}
       in State.modify' $ \g ->
            Event.armDelayed
              DelayedKind.Ordinary
              Keyword.Engine.epicCopy
              (Projection.delayedSnapshotOf oid g)
              oid
              (Game.acquisitionOf oid g)
              Nothing
              controller
              (Map.singleton Keyword.Engine.epicSlot (Binding.toObject oid))
              (Just TurnWindow.AnyTurn)
              (Just Expiry.Type.Never)
              g {GameState.snapshots = (GameState.snapshots g) {Snapshots.stackArchive = Map.insert oid archived (Snapshots.stackArchive (GameState.snapshots g))}}

-- CR 702.192a: file the resolving spell's names under its controller, answering
-- whether none of them was there already.
--
-- Called from both of CR 608's resolving roads, here and Parun.Engine.Stack
-- (CR 608.3), and from neither fizzle. The names come off the PROJECTION, so a
-- copy files the copied name (CR 707.2). No test observes the permanent road.
noteResolved :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game Bool
noteResolved oid controller = do
  gs <- State.get
  let names = Projection.namesOf oid gs
      earlier = Map.findWithDefault Set.empty controller (History.resolvedNames (GameState.history gs))
  State.put gs {GameState.history = (GameState.history gs) {History.resolvedNames = Map.insertWith Set.union controller names (History.resolvedNames (GameState.history gs))}}
  pure (Set.disjoint names earlier)

-- CR 702.192a's two SPELL abilities, performed last: the delayed ability, armed
-- only on the first resolution of the name (`firstOfName`), and "exile this
-- spell".
--
-- Answers whether the spell left the stack, so finishSpell's move is skipped. A
-- copy is exiled too, and CR 704.5e then ends it.
--
-- The keyword is read off the PROJECTION. Expiry.Never makes the ability
-- repeat, and it binds this id for Keyword.paradigmCopy to find in
-- Snapshots.stackArchive
-- (echocasting-symposium-has-its-target-player-create-a-copy-of-your-creature).
applyParadigm :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Bool -> Game.Type.Game Bool
applyParadigm settle oid controller firstOfName = do
  gs <- State.get
  if not (Keyword.Engine.hasParadigm (Map.keysSet (Projection.keywordsOf oid gs)))
    then pure False
    else do
      Monad.when firstOfName . State.modify' $
        Event.armDelayed
          DelayedKind.Ordinary
          Keyword.Engine.paradigmCopy
          (Projection.delayedSnapshotOf oid gs)
          oid
          (Game.acquisitionOf oid gs)
          Nothing
          controller
          (Map.singleton Keyword.Engine.paradigmSlot (Binding.toObject oid))
          (Just TurnWindow.AnyTurn)
          (Just Expiry.Type.Never)
      Event.changeZone settle oid Zone.Exile
      pure True

-- CR 702.99a's spell ability, performed last. Answers whether the card left the
-- stack, so finishSpell's move is skipped and no buyback or rebound row is
-- installed over it.
--
-- The keyword is read off the PROJECTION. "Represented by a card" is
-- Source.OfCard alone: a cast copy (CR 707.12) or a spell copy (CR 707.10) is
-- not a card, so is never encoded again.
applyCipher :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game Bool
applyCipher settle oid controller = do
  gs <- State.get
  let represented = case fmap Object.source (Game.lookupObject oid gs) of
        Just (Source.OfCard _) -> True
        _ -> False
      creature c = Projection.controllerOf c gs == Just controller && Set.member CardType.Creature (Projection.cardTypesOf c gs)
      offered = filter creature (Set.toList (GameState.battlefield gs))
  picked <-
    if represented && Map.member Keyword.Cipher (Projection.keywordsOf oid gs)
      then Game.mayChooseAmong (\decider who -> Prompt.ChooseEncode decider who oid) controller offered
      else pure Nothing
  case picked of
    Nothing -> pure False
    Just chosen -> do
      landed <- Event.changeZoneReturning settle oid Zone.Exile
      -- CR 702.99b: filed only where the card reached exile, not where a
      -- replacement sent it elsewhere.
      State.modify' $ \g ->
        let arrived = filter (\x -> Set.member x (GameState.exile g)) (Foldable.toList landed)
         in g {GameState.links = (GameState.links g) {Links.encoded = Foldable.foldr (\x -> Map.insert x chosen) (Links.encoded (GameState.links g)) arrived}}
      pure (not (Foldable.null landed))

-- CR 608.2n / 702.27a / 702.88a / 716.3d / 721.3d: where the spell goes as the
-- last part of its resolution: its owner's graveyard, unless buyback, rebound,
-- bank, the Adventure's exile or the Omen's shuffle replaces that move.
--
-- Only for a spell that RESOLVES (CR 608.2b). What a rider leaves BEHIND is
-- written onto the id the move RETURNS (CR 400.7).
--
-- The Adventure and Omen riders are keyed on the CHOSEN FACE's spell type, read
-- off Projection.spellFaceOf so a copy asks of the copy (CR 707.2, 716.3c,
-- 721.3c).
--
-- Every rewrite is INSTALLED as rows so CR 616.1's loop orders it
-- against every other row on the move. Rebound's delayed ability and the
-- Adventure's play permission are armed after the move, only where
-- Replacement.rowApplied says that row moved the card (CR 614.6).
finishSpell :: Settle.Settle -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> PlayerId.PlayerId -> Game.Type.Game ()
finishSpell settle oid face controller =
  let -- Mint one of CR 608.2n's riders when its rule's own condition holds, keeping
      -- the timestamp that identifies the row to Replacement.rowApplied.
      rowWhen holds install = if holds then fmap Just (State.state (install oid controller)) else pure Nothing
      -- For as long as the card stays exiled (CR 716.3d): leaving exile mints a
      -- new incarnation, which clears the field (CR 400.7).
      permission newId =
        -- CR 716.3d says nothing about mana, so the Adventure half is cast for
        -- its printed cost, and it counts no plays.
        (ExilePlayPermission.defaultValue controller newId)
          { -- This IS rule 716.3d's permission, and so the one its next sentence
            -- excludes the Adventure half from.
            ExilePlayPermission.origin = PlayPermissionOrigin.Adventure
          }
   in do
        bought <- State.gets (maybe False Object.boughtBack . Game.lookupObject oid)
        Monad.when bought (State.modify' (snd . Replacement.installBuybackReturn oid controller))
        -- The Omen row shuffles by itself, so its timestamp is not kept.
        Monad.when (Card.isOmen face) (State.modify' (snd . Replacement.installOmenShuffle oid controller))
        rebounds <- State.gets (reboundApplies oid controller)
        reboundRow <- rowWhen rebounds Replacement.installReboundExile
        banks <- State.gets (castFromHandWith Keyword.Engine.hasBank oid controller)
        bankRow <- rowWhen banks Replacement.installBankExile
        adventureRow <- rowWhen (Card.isAdventure face) Replacement.installAdventureExile
        landed <- Event.changeZoneWithCause settle Nothing (Relocation.plain oid Zone.Graveyard) {Relocation.resolving = True}
        moved <- State.get
        let took = maybe False (\ts -> Replacement.rowApplied oid ts moved)
        Foldable.for_ landed $ \newId -> do
          -- CR 702.88a: part of the SAME rewrite as the exile, so armed only
          -- where that rewrite moved the card.
          Monad.when (took reboundRow) $
            State.modify' (\g -> Event.armDelayed DelayedKind.Ordinary Keyword.Engine.reboundUpkeep (Projection.delayedSnapshotOf newId g) newId (Game.acquisitionOf newId g) Nothing controller (Map.singleton Keyword.Engine.reboundSlot (Binding.toObject newId)) (Just TurnWindow.AnyTurn) Nothing g)
          -- Memory Bank, likewise.
          Monad.when (took bankRow) (State.modify' (Bank.record newId))
          -- CR 716.3d, likewise.
          Monad.when (took adventureRow) . State.modify' $ \gs ->
            gs
              { GameState.objects =
                  Map.adjust (\o -> o {Object.playPermissions = Object.playPermissions o <> [permission newId]}) newId (GameState.objects gs)
              }

reboundApplies :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
reboundApplies = castFromHandWith Keyword.Engine.hasRebound

-- CR 702.88a's two conditions, and bank's: `has` the keyword, and cast from
-- hand. The keyword is read off the PROJECTION and not
-- off the face (CR 613.1f). The zone is Object.castFrom's, Nothing for a copy not
-- cast (CR 707.10).
--
-- "YOUR hand" (CR 109.5;
-- data/scenarios/cast-restriction/cr-702-88a-a-rebound-spell-alice-casts-out-of-bob-s-hand-is-not-exiled.json).
castFromHandWith :: (Set.Set Keyword.Keyword -> Bool) -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
castFromHandWith has oid controller gs =
  let fromOwnHand obj = Object.castFrom obj == Just (CastOrigin.FromZone Zone.Hand) && Object.castFromPileOf obj == Just controller
   in has (Map.keysSet (Projection.keywordsOf oid gs))
        && maybe False fromOwnHand (Game.lookupObject oid gs)

-- CR 608.2: the executor shared by an activated and a triggered ability on the
-- stack, `srcId` being the effect source (CR 113.7) and `stackId` the ability
-- object's own id.
--
-- The bindings are re-read before EACH effect (CR 608.2c), but CR 608.2b's
-- question is asked ONCE off the pre-fold snapshot: re-deriving the fizzle
-- mid-fold would let a token a Create just minted rescue an ability whose every
-- target is gone.
resolveModesWith :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> [(ModeInstance.ModeInstance, Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> Game.Type.Game ()
resolveModesWith runSubgame stackId srcId modes = do
  before <- State.get
  resolveChosenModes runSubgame stackId srcId modes
  -- CR 607.2d: a choice the ability made for itself ends with it.
  State.modify' (Common.endOwnChoices stackId srcId before (Foldable.concatMap (Foldable.toList . Mode.allEffects . snd) modes))

resolveChosenModes :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> [(ModeInstance.ModeInstance, Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> Game.Type.Game ()
resolveChosenModes runSubgame stackId srcId modes = do
  gs <- State.get
  case Game.lookupObject stackId gs of
    Nothing -> pure ()
    Just obj ->
      -- CR 700.2d: instance-named, not printed-named, or two instances of one
      -- repeated mode would collapse in this union. The "that player controls"
      -- atoms are baked here too, since CR 608.2b re-judges each against the
      -- declaration CR 603.3d offered; an ability whose environment binds no
      -- player leaves them standing, admitting nothing.
      --
      -- Engine.placeBorne bakes and then renames, where this renames and then
      -- bakes; the bake never reads the names a mode DECLARES (Modal.ownSlot),
      -- so the order does not matter (Parun.ModalSpec's "a repeated mode on a
      -- trigger keeps").
      let printedSlots = Target.bakeSlots (Binding.playerSlots (Object.bindings obj)) (Map.unions (fmap (uncurry Modal.modeInstanceTargetSlots) modes))
          -- CR 608.2b judges a "for each opponent" slot per copy it bound;
          -- instanceView folds the copies back under the printed name.
          slots = Target.boundCopies (Map.keysSet (Object.bindings obj)) printedSlots
          chosen = Binding.targetsOf (Object.bindings obj)
          legalSlot slot recipients = case Map.lookup slot slots of
            -- A slot declaring no target is a RESERVED binding, never illegal;
            -- CR 702.26b still applies to it
            -- (docs/decisions/whether-a-phased-out-creature-connives-or-explores.md).
            Nothing -> Phasing.existing gs recipients
            -- CR 608.2b, per RECIPIENT, for the ABILITY's controller. `srcId`
            -- stays the source though it may be gone (CR 113.7).
            Just targetSlot -> Target.stillLegalAmong (Slots.resolvingKind stackId gs) (Slots.resolvingAbilityName stackId gs) (Slots.resolvingRequirements stackId gs) (Just effectController) (Object.bindings obj) (Game.readingAcquisition stackId srcId gs srcId) srcId targetSlot recipients gs
          legal = Map.mapWithKey legalSlot chosen
          removed = fizzles slots legal
          -- CR 113.8 / 603.3a: stamped at the ability's creation, so a stolen
          -- permanent's later controller must not override it.
          effectController = Object.owner obj
          resolutionWith targets = Resolution.MkResolution {Resolution.resolving = stackId, Resolution.source = srcId, Resolution.controller = effectController, Resolution.legal = targets}
          resolveOne (mi, mode) =
            withDefinedSlots stackId mi mode $
              let idx = ModeInstance.index mi
                  -- CR 700.2d: applied to both maps so they cannot disagree.
                  instanceView :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
                  instanceView = Modal.instanceView printedSlots mi (Mode.targetSlots mode)
                  indexedClauses = zip (fmap ClauseIndex.MkClauseIndex [0 ..]) (Foldable.toList (Mode.clauses mode))
                  applyOne began eff = instructed $ do
                    -- Both maps must come from the SAME live bindings
                    -- (CR 608.2c), or one loses what the other just gained.
                    bindingsNow <- State.gets (liveBindings obj stackId)
                    let chosenNow = Binding.targetsOf bindingsNow
                        legalNow = Map.mapWithKey legalSlot chosenNow
                    Resolve.Effect.applyEffectAsOf began runSubgame (resolutionWith (instanceView legalNow)) (instanceView chosenNow) eff
                  -- CR 701.55d's per-player limb, the spell loop's twin,
                  -- re-reading the live bindings likewise.
                  performLimb limbIdx facing (answers, ran) = case lookup limbIdx indexedClauses of
                    Nothing -> pure (answers, ran)
                    Just limb -> do
                      gateBindings <- State.gets (liveBindings obj stackId)
                      let legalHere = instanceView (Map.mapWithKey legalSlot (Binding.targetsOf gateBindings))
                          boundHere = Map.keysSet (instanceView (Set.empty <$ Map.filter (/= Binding.unfilled) gateBindings))
                      gated <- gateHolds effectController stackId srcId (instanceView (gateTargets slots legalSlot gateBindings)) gateBindings limb
                      let act = asCostWhenNamed indexedClauses limbIdx (Common.applyClause (Resolve.Effect.settleWith runSubgame) stackId srcId applyOne limb)
                      before <- State.get
                      (_, _, admitted, answers2) <-
                        if gated
                          then
                            mayAndGate
                              limb
                              (exercises (namedByCouldnt indexedClauses limbIdx) (IfTaken.Engine.namedAsCost indexedClauses limbIdx) (resolutionWith legalHere) idx limbIdx boundHere (Just facing) Set.empty Seq.empty limb)
                              Seq.empty
                              (payGateAdmits runSubgame stackId srcId effectController idx limbIdx (instanceView . Map.mapWithKey legalSlot . Binding.targetsOf . liveBindings obj stackId) (Just facing) Set.empty answers act limb)
                              answers
                          else pure (False, Seq.empty, False, answers)
                      Monad.when (admitted && not (clauseRunsWithOffer limb)) act
                      after <- State.get
                      pure (answers2, recordTaken (namedByCouldnt indexedClauses limbIdx && Common.asksForNone (resolutionWith legalHere) before limb) limb admitted before after limbIdx ran)
               in -- CR 608.2e's clause is what each gate covers. Run only when
                  -- `removed` is False. Its last component is the clauses taken.
                  foldActions
                    (Resolve.Effect.settleWith runSubgame)
                    ( \(answers, picked, ran) (cIdx, clause) -> Restart.from $ do
                        -- CR 118.12's "If you do" first, as in the spell loop
                        -- (data/scenarios/combat-cost's "declining to return
                        -- Aetherplasm").
                        let hangs = IfTaken.Engine.holds ran clause
                        -- CR 701.46a's printed "if" next, read against `srcId`,
                        -- since the rule says "this permanent", but off the
                        -- LIVE bindings of the STACK object (CR 608.2c), where
                        -- this resolution's slots are bound.
                        gateBindings <- State.gets (liveBindings obj stackId)
                        gated <- if hangs then gateHolds effectController stackId srcId (instanceView (gateTargets slots legalSlot gateBindings)) gateBindings clause else pure False
                        -- CR 603.5 / 608.2d: then the printed "may", as in the
                        -- spell loop. It is scoped to its own clause
                        -- (Parun.LibraryOrderSpec's Eccentric Farmer case).
                        let legalNowForMay = instanceView (Map.mapWithKey legalSlot (Binding.targetsOf gateBindings))
                            boundNowForMay = Map.keysSet (instanceView (Set.empty <$ Map.filter (/= Binding.unfilled) gateBindings))
                        -- CR 608.2d's "or" BEFORE the "may", with the branches
                        -- filtered as in the spell loop (Parun.ResolveSpec's
                        -- "an untapped Piker leaves Teardrop Kami").
                        let eligible i = case lookup i indexedClauses of
                              Nothing -> pure False
                              Just sibling -> do
                                held <- gateHolds effectController stackId srcId (instanceView (gateTargets slots legalSlot gateBindings)) gateBindings sibling
                                State.gets (\gsNow -> held && not (Common.clauseIsImpossible Feasibility.AsOption (resolutionWith legalNowForMay) gsNow sibling))
                        -- CR 701.55d, ahead of the ordinary either-or, as in
                        -- the spell loop.
                        case facedVillainously picked cIdx clause of
                          Just (orElse, limbs) | gated -> do
                            (answers2, ran2) <- villainousPass (resolutionWith legalNowForMay) idx orElse limbs (limbSlots indexedClauses limbs) performLimb (answers, ran)
                            pure (answers2, Map.insert (NonEmpty.head limbs) (AnnouncedBranches.MkAnnouncedBranches False Map.empty Map.empty) picked, ran2)
                          _ -> do
                            (announced, committed, picked2) <- if gated then chosenBranch runSubgame (resolutionWith legalNowForMay) idx cIdx eligible (\x -> lookup x indexedClauses) picked clause else pure (Just Set.empty, Set.empty, picked)
                            let branch = maybe True (not . Set.null) announced
                                attempt seats prior (answersIn, ranIn) = do
                                  -- CR 118.12: the "may" and the cost, in
                                  -- printed order (mayAndGate), against the
                                  -- live bindings (CR 608.2c).
                                  let act = Replay.replaying (chosenAhead cIdx clause picked2) (asCostWhenNamed indexedClauses cIdx (Common.applyClause (Resolve.Effect.settleWith runSubgame) stackId srcId applyOne clause))
                                  before <- State.get
                                  (taken, made, admitted, answers2) <-
                                    if branch
                                      then
                                        mayAndGate
                                          clause
                                          (exercises (namedByCouldnt indexedClauses cIdx) (IfTaken.Engine.namedAsCost indexedClauses cIdx) (resolutionWith legalNowForMay) idx cIdx boundNowForMay seats committed prior clause)
                                          prior
                                          (payGateAdmits runSubgame stackId srcId effectController idx cIdx (instanceView . Map.mapWithKey legalSlot . Binding.targetsOf . liveBindings obj stackId) seats committed answersIn act clause)
                                          answersIn
                                      else pure (False, prior, False, answersIn)
                                  Monad.when (admitted && not (clauseRunsWithOffer clause)) act
                                  after <- State.get
                                  pure ((answers2, recordTaken (namedByCouldnt indexedClauses cIdx && Common.asksForNone (resolutionWith legalNowForMay) before clause) clause admitted before after cIdx ranIn), made, taken)
                            (answers2, ran2) <- mayPass (resolutionWith legalNowForMay) announced clause attempt (answers, ran)
                            pure (answers2, picked2, ran2)
                    )
                    (Map.empty, Map.empty, Set.empty)
                    indexedClauses
          -- CR 603.2h: the clause "Do this only once each turn" qualifies, the
          -- record taking it spends, and whether an earlier instance already
          -- spent it, so that this one does nothing (Nykthos Paragon's ruling
          -- of 2021-06-18). A clause ahead of the one named spends nothing
          -- (Planetarium of Wan Shi Tong's ruling of 2025-10-02;
          -- planetarium-of-wan-shi-tong-*).
          instruction = case Object.source obj of
            Source.OfTrigger triggered -> InstructionLimit.instructionRecord effectController triggered
            _ -> Nothing
          spent = maybe False (InstructionLimit.instructionSpent gs . snd) instruction
       in do
            Monad.when removed (noteUnresolved ResolutionMoment.NoLegalTarget stackId)
            Monad.unless removed $ do
              recordAbilityResolution obj
              Monad.unless spent $ do
                chooseDefendingPlayer stackId srcId effectController (fmap snd modes)
                folds <- traverse resolveOne modes
                Foldable.for_ instruction $ \(named, record) ->
                  Monad.when (Foldable.any (\(_, _, ran) -> Set.member named ran) folds) (State.modify' (InstructionLimit.instructionTaken record))
            State.modify' (Game.cease stackId)
            Monad.unless removed (recordAbilityFinished effectController obj)

-- CR 802.2a: the one defending player (CR 506.2) a resolving ability's
-- "defending player" names where neither its source nor the damager it bound is
-- or was attacking, chosen by its controller. Asked only of text reading the
-- role, and elided at one defending player (Game.chooseAmong). As the ability
-- resolves rather than as it is put on the stack:
-- docs/decisions/when-a-defending-player-no-attacker-resolves-is-chosen.md.
chooseDefendingPlayer :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> [Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Game.Type.Game ()
chooseDefendingPlayer stackId srcId controller modes = do
  gs <- State.get
  let bindings = Slots.resolvingBindings stackId gs
      framed = Projection.framedByBindings gs bindings (Projection.sourceContext gs (Just controller) srcId)
  Monad.when (Foldable.any Mentions.readsDefendingPlayer modes && Map.notMember Binding.chosenDefendingPlayers bindings && Foldable.null (Filter.defendingPlayers framed)) $ do
    picked <- Players.chooseOne controller srcId Nothing (Players.defendersToChoose controller gs)
    Foldable.for_ picked (State.modify' . Common.overHolderBindings stackId . Map.insert Binding.chosenDefendingPlayers . Binding.toPlayer)

-- CR 608.2n / 608.2i: file this resolution, for a clause asking how many times
-- the ability has resolved this turn.
--
-- BEFORE the clauses run and AFTER CR 608.2b's fizzle, so the count includes
-- the resolution asking. A copy carries the original's Source (CR 707.10b), so
-- the two are one key.
recordAbilityResolution :: Object.Object -> Game.Type.Game ()
recordAbilityResolution obj = case Object.source obj of
  Source.OfAbility activated -> State.modify' (Event.recordEvent (GameEvent.ActivatedAbilityResolved activated))
  Source.OfTrigger triggered -> State.modify' (Event.recordEvent (GameEvent.TriggeredAbilityResolved triggered))
  _ -> pure ()

-- CR 608.2n: file the END of an object-borne triggered ability's resolution,
-- after it leaves the stack, so a permanent its instructions put onto the
-- battlefield sees it finish (Tom Bombadil's ruling of 2023-06-16). No card
-- watches an activated or a sourceless inherent ability finish.
recordAbilityFinished :: PlayerId.PlayerId -> Object.Object -> Game.Type.Game ()
recordAbilityFinished controller obj = case Object.source obj of
  Source.OfTrigger triggered ->
    State.modify'
      ( Event.recordEvent
          ( GameEvent.TriggeredAbilityFinished
              AbilityTriggered.MkAbilityTriggered
                { AbilityTriggered.source = TriggerSource.OfObject (TriggeredAbilitySource.source triggered),
                  AbilityTriggered.controller = controller,
                  AbilityTriggered.ability = TriggeredAbilitySource.ability triggered,
                  AbilityTriggered.stackObject = Nothing,
                  AbilityTriggered.causers = Map.empty,
                  AbilityTriggered.printed = TriggeredAbilitySource.printed triggered,
                  AbilityTriggered.acquisition = TriggeredAbilitySource.acquisition triggered,
                  AbilityTriggered.audience = TriggeredAbilitySource.audience triggered,
                  AbilityTriggered.firedIn = Nothing
                }
          )
      )
  _ -> pure ()

-- CR 118.12 / 118.3: is this clause the "[do something]" of some clause's "If
-- you can't", so that it is not started unless it can be done in full?
namedByCouldnt :: [(ClauseIndex.ClauseIndex, Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> ClauseIndex.ClauseIndex -> Bool
namedByCouldnt indexed cIdx =
  Foldable.any
    ( \(_, clause) -> case Clause.ifTaken clause of
        Just (IfTaken.Couldnt named) -> Foldable.elem cIdx named
        _ -> False
    )
    indexed

-- One instruction, come to again whole where a player leaves during it (CR
-- 104.3a), but inside an event under way, which its clause is.
instructed :: Game.Type.Game () -> Game.Type.Game ()
instructed body = do
  open <- State.gets Event.eventOpen
  if open then body else Restart.whole body

-- CR 118.12: a clause another names with "If [a player] does", "doesn't" or
-- "can't" (Clause.ifTaken) is a cost, so its instructions run under
-- Event.payingOnResolution (Library of Leng's ruling: "costs aren't effects").
asCostWhenNamed :: [(ClauseIndex.ClauseIndex, Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> ClauseIndex.ClauseIndex -> Game.Type.Game a -> Game.Type.Game a
asCostWhenNamed indexed cIdx body =
  if IfTaken.Engine.namedAsCost indexed cIdx then Event.payingOnResolution True body else body

-- CR 118.12: a clause's ordinal is recorded exactly when its instructions ran.
--
-- A MANDATORY clause is admitted whether or not it can be carried out, so it is
-- recorded only when the board shows the payment between `before` (ahead of its
-- CR 118.12 gate) and `after`. An optional one needs no such test: CR 608.2d
-- already declines it where it is impossible (`exercises`), and a draw out of a
-- face-down pile names only a card it admits
-- (docs/decisions/a-resolution-time-draw-out-of-a-face-down-pile.md).
--
-- `vacuous` marks the "[do something]" of an "If you can't" that asked for none
-- (CR 107.2), which changes no board and was done all the same
-- (trigger-happy-on-lich-sacrifices-nothing-and-loses-nobody-the-game).
--
-- (Parun.ResolveSpec's "Victimize with no creature to sacrifice", on both
-- loops; no test observes the two CR 701.55d limb sites.)
recordTaken :: Bool -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool -> GameState.GameState -> GameState.GameState -> ClauseIndex.ClauseIndex -> Set.Set ClauseIndex.ClauseIndex -> Set.Set ClauseIndex.ClauseIndex
recordTaken vacuous clause admitted before after cIdx ran =
  let happened = case Clause.optionality clause of
        Optionality.Mandatory -> vacuous || Common.carriedOut (Clause.effects clause) before after
        Optionality.Optional _ _ -> True
   in if admitted && happened then Set.insert cIdx ran else ran

-- CR 608.2b: the target recipients a clause gate reads: each target slot's
-- chosen recipients narrowed by the legality judged as the resolution began; a
-- binding on no target slot passes whole.
gateTargets :: Map.Map SlotName.SlotName slot -> (SlotName.SlotName -> Set.Set Recipient.Recipient -> Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
gateTargets slots legalSlot = Map.mapWithKey (\slot recipients -> if Map.member slot slots then legalSlot slot recipients else recipients) . Binding.targetsOf

-- CR 701.46a / 701.37a: does this clause's printed "if" hold? Asked as the
-- clause is REACHED (CR 608.2c) and BEFORE `exercises`, so no prompt is raised
-- whose answer cannot matter. `source` is the source PERMANENT, not the ability
-- on the stack (CR 113.7a).
--
-- CR 608.2h's view, not the live one: an earlier clause may have moved the
-- object. Of the targets, only those legal as the resolution BEGAN
-- (gateTargets, CR 608.2b). `bindings` is the live map under the printed slot
-- names, unlike `chosen`, which the caller projected into CR 700.2d's mode
-- instance (dead-ringers-destroys-nothing-when-one-target-is-illegal).
gateHolds :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game Bool
gateHolds controller resolving source chosen bindings clause = case Clause.condition clause of
  Nothing -> pure True
  Just condition -> do
    gs <- State.get
    -- CR 701.8a: Filter.WouldDestroy's read, filled here alone: a clause's if is
    -- the one position Parun.FilterPositionLintSpec admits the atom in.
    let context = (Slots.effectContext gs (Resolution.MkResolution {Resolution.resolving = resolving, Resolution.source = source, Resolution.controller = controller, Resolution.legal = chosen}) bindings) {Filter.wouldDestroy = fmap (Projection.viewsOf gs) . wouldDestroyOf gs}
    pure (Condition.holds (Projection.viewWithLastKnownAnywhere gs) context gs source condition)

-- CR 701.8a / 608.2b: the permanents the spell `oid` would destroy if it
-- resolved now, for Filter.WouldDestroy. Equinox's rulings bound it: what
-- resolving "right then" would destroy (2013-09-20), and nothing a choice, a
-- random pick, an indirect effect or a game rule would (2008-10-01,
-- 2004-10-04). So a spell CR 608.2b would remove destroys nothing (no test
-- observes it); only a clause with no "may", "or", payment or "if you do"
-- counts, its printed "if" asked at its turn; and only a top-level destroy
-- (Slots.foreseen) whose reference needs no choice (Slots.namesWithoutChoice),
-- against the targets still legal. An indestructible permanent it names is not
-- destroyed (CR 702.12b); one with a regeneration shield would be (CR 701.19a).
--
-- Each destroy is judged on the board the spell's own instructions before it
-- leave (CR 608.2c), carried out on a copy where they modify permanents or name
-- them without a choice
-- (equinox-counters-a-spell-that-takes-indestructible-away-before-destroying-the-land,
-- equinox-counters-a-spell-that-names-what-it-destroys-first).
--
-- Unprinted: an activated or triggered ability as the candidate answers
-- nothing. Scryfall o:"would destroy", 2026-12-20, finds Equinox alone, whose
-- target is a spell.
wouldDestroyOf :: GameState.GameState -> ObjectId.ObjectId -> [ObjectId.ObjectId]
wouldDestroyOf gs oid = case (Game.lookupObject oid gs, Projection.spellFaceOf oid gs) of
  (Just obj, Just face)
    | Object.zone obj == Zone.Stack && Slots.resolvingKind oid gs == StackObjectKind.Spell && not (targetsAllIllegal oid gs) ->
        let bindings = Object.bindings obj
            controller = spellController obj oid gs
            slots = Slots.targetSlotsOf obj oid gs face
            modeOwnedSlots = Map.union (Modal.modesTargetSlots (Binding.modesOf bindings) (Face.spell face)) (Game.splicedTargetSlots obj gs)
            legalSlot slot recipients = case Map.lookup slot slots of
              Nothing -> recipients
              Just targetSlot -> Target.stillLegalAmong (Slots.resolvingKind oid gs) Nothing (Slots.resolvingRequirements oid gs) (Just controller) bindings (Game.acquisitionOf oid gs) oid targetSlot recipients gs
            legal = Map.mapWithKey legalSlot (Binding.targetsOf bindings)
            unconditional clause = case Clause.optionality clause of
              Optionality.Mandatory -> Maybe.isNothing (Clause.orElse clause) && Maybe.isNothing (Clause.payGate clause) && Maybe.isNothing (Clause.ifTaken clause)
              Optionality.Optional _ _ -> False
            -- CR 608.2c: the legal targets, and whatever a clause before named.
            named board = Map.union legal (Binding.targetsOf (Slots.slotBindings oid board))
            carriedOut (board, doomed) ((mi, mode), clause) =
              let legalHere = Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) (named board)
                  gated = Foldable.all (Condition.holds (Projection.viewWithLastKnownAnywhere board) (Slots.effectContext board (Resolution.ofSource oid controller legalHere) (Slots.slotBindings oid board)) board oid) (Clause.condition clause)
               in if unconditional clause && gated
                    then fst (Foldable.foldl' (instruction mi mode) ((board, doomed), Nothing) (Clause.effects clause))
                    else (board, doomed)
            -- `previous` is the change before this one, by the board it began
            -- on, for a joined one's values (Common.applyClauseStep). No card
            -- observes it.
            instruction mi mode ((board, doomed), previous) effect =
              let legalHere = Modal.instanceView modeOwnedSlots mi (Mode.targetSlots mode) (named board)
                  objects ref = if Slots.namesWithoutChoice ref then Slots.objectRefObjects (Resolution.ofSource oid controller legalHere) board ref else []
                  change = Common.changeOf effect
                  began = case previous of
                    Just (before, was) | Maybe.isJust change && change == before -> was
                    _ -> board
                  next = case Slots.foreseen effect of
                    Nothing -> (board, doomed)
                    Just (Foreseen.Destroys ref) -> (board, doomed <> Event.doomedAmong (Common.asCausedBy (Resolution.ofSource oid controller legalHere) board) board (filter (\x -> Set.member x (GameState.battlefield board)) (objects ref)))
                    Just (Foreseen.Modifies modify) -> (Arms.Damage.modified began (Resolution.ofSource oid controller legalHere) modify (objects (ModifyTarget.ref modify)) board, doomed)
                    Just (Foreseen.Names bind) -> (Common.objectsBound oid (Just (BindObjects.slot bind)) (objects (BindObjects.objects bind)) board, doomed)
               in (next, Just (change, began))
         in ListUtils.nubOrd . snd $ Foldable.foldl' carriedOut (gs, []) (Foldable.concatMap (\m -> fmap ((,) m) (Foldable.toList (Mode.clauses (snd m)))) (Slots.modesOf oid gs))
  _ -> []

-- CR 608.2d: which branch of an either-or clause pair happens. Answers the
-- players who announced THIS branch, Nothing for a clause naming no sibling,
-- and beside them the seats the announcement COMMITTED. Not a bound slot:
-- `exercises` and `payGateAdmits` read bindings captured before this question
-- was asked.
--
-- Asked ONCE per group, at whichever branch the fold reaches first, and
-- memoised in `picked` under the group's LOWEST ordinal. Separate from what
-- `IfTaken.holds` reads, which is what RAN rather than what was CHOSEN: a
-- sibling is excluded even when the winner does nothing.
--
-- Per player in APNAP order (CR 101.4). Where EVERY branch carries its own
-- decline (`declinesAlone`), "neither" is offered too, and a seat that
-- announced a branch is held to it (Parun.ResolveSpec's "a seat that announced
-- the damage is held"). A pair answered with no prompt commits nobody.
--
-- Only possible branches are offered (`eligible`), and per seat only those that
-- seat can pay for (CR 118.3) and carry out; one survivor is forced, none
-- announces nothing (Parun.ResolveSpec's "a seat who cannot pay the sacrifice",
-- eumidian-wastewaker-offers-no-discard-to-an-empty-handed-defender). An answer
-- not on offer reads as "neither" where that is offered, else as the first
-- branch.
--
-- CR 101.4: what a branch asks of a seat is chosen with its announcement and
-- undone (Common.announcing), and the branch is performed from those answers
-- (`chosenAhead`;
-- cr-101-4-eumidian-wastewaker-s-controller-picks-a-sacrifice-before-the-defender-chooses).
--
-- A RANDOM group (OrElse.selection) asks nobody: OrElse.count distinct
-- survivors are drawn. A DRAFTED group (OrElse.drafted) asks over three of them.
--
-- A VILLAINOUS pair never reaches the unanswered half: both callers route it to
-- `villainousPass` and file an empty answer map here (CR 701.55d).
chosenBranch :: Game.Type.Game Result.Result -> Resolution.Resolution -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> (ClauseIndex.ClauseIndex -> Game.Type.Game Bool) -> (ClauseIndex.ClauseIndex -> Maybe (Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))) -> Map.Map ClauseIndex.ClauseIndex AnnouncedBranches.AnnouncedBranches -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game (Maybe (Set.Set PlayerId.PlayerId), Set.Set PlayerId.PlayerId, Map.Map ClauseIndex.ClauseIndex AnnouncedBranches.AnnouncedBranches)
chosenBranch runSubgame resolution idx cIdx eligible limbOf picked clause = case Clause.orElse clause of
  Nothing -> pure (Nothing, Set.empty, picked)
  Just orElse ->
    let branches = orElseLimbs cIdx orElse
        key = NonEmpty.head branches
        won answers = Map.keysSet (Map.filter (Set.member cIdx) answers)
        settled memo = let mine = won (AnnouncedBranches.branches memo) in (Just mine, if AnnouncedBranches.committing memo then mine else Set.empty)
        plainly answers = AnnouncedBranches.MkAnnouncedBranches False answers Map.empty
        -- Bound before the clause runs, for its "the players who chose it".
        -- `exercises` and `payGateAdmits` read bindings captured earlier, so
        -- they take the plain set instead.
        answer memo picked' = do
          let (announced, committed) = settled memo
          State.modify' (bindPlayersSlot (Resolution.resolving resolution) Binding.facingPlayers (won (AnnouncedBranches.branches memo)))
          pure (announced, committed, picked')
        neither = Foldable.all (maybe False (declinesAlone (OrElse.chooser orElse)) . limbOf) branches
        seatCanTake seat branch gsNow = case limbOf branch of
          Nothing -> True
          Just limb ->
            ( case Clause.payGate limb of
                Just gate | gatesOnPayment (OrElse.chooser orElse) gate -> Common.gateAffordable resolution seat gate gsNow
                _ -> True
            )
              && not (Common.clauseIsImpossibleFor Binding.facingPlayers seat Feasibility.AsOption resolution gsNow limb)
        -- The instruction whose choices each seat makes with its announcement,
        -- for a group foldActions performs as one event.
        choosing branch = do
          Monad.guard (Foldable.all (maybe False plainLimb . limbOf) branches)
          limb <- limbOf branch
          Monad.guard (Common.choosesAhead (Foldable.toList (Clause.effects limb)))
          Maybe.listToMaybe (Foldable.toList (Clause.effects limb))
     in case Map.lookup key picked of
          Just memo -> answer memo picked
          Nothing -> do
            gs <- State.get
            offered <- Monad.filterM eligible (NonEmpty.toList branches)
            memo <- case offered of
              [] -> pure (plainly Map.empty)
              [forced] -> pure (plainly (Map.fromList (fmap (\chooser -> (chooser, Set.singleton forced)) (Common.apnapDecidersOf (OrElse.chooser orElse) resolution gs))))
              _ | OrElse.selection orElse == CardSelection.AtRandom -> do
                -- Nobody chooses; the drawn branches run for the chooser's
                -- seats as a forced one does.
                drawn <- Set.fromList <$> Game.drawDistinct Prompt.RandomClause (OrElse.count orElse) offered
                pure (plainly (Map.fromList (fmap (\chooser -> (chooser, drawn)) (Common.apnapDecidersOf (OrElse.chooser orElse) resolution gs))))
              _ -> do
                let choosers = Common.apnapDecidersOf (OrElse.chooser orElse) resolution gs
                    several = Foldable.length choosers > 1
                    -- A drafted group is three of what is possible, drawn at random
                    -- (docs/decisions/whether-davriel-offers-what-cannot-be-done.md).
                    shortlisted able
                      | OrElse.drafted orElse && Foldable.length able > 3 = (\drawn -> filter (\branch -> Foldable.elem branch drawn) able) <$> Game.drawDistinct Prompt.RandomClause 3 able
                      | otherwise = pure able
                    told made = fmap (\(who, _, objects) -> (who, objects)) (Seq.filter (\(_, _, objects) -> not (Set.null objects)) made)
                -- CR 101.4b: each chooser is told the branches announced before
                -- theirs. CR 800.4g: another player answers for one who has
                -- left, and the branch is still that seat's (no card observes
                -- it).
                fmap (\(_, answers, ahead) -> AnnouncedBranches.MkAnnouncedBranches neither answers ahead) $
                  Foldable.foldlM
                    ( \(made, answers, ahead) chooser -> do
                        -- CR 608.2d per SEAT.
                        able <- Monad.filterM (State.gets . seatCanTake chooser) offered
                        mine <- shortlisted able
                        let fallback opts = if neither then Nothing else Just (NonEmpty.head opts)
                            filtered opts answered = case answered of
                              Just branch | Foldable.elem branch opts -> Just branch
                              _ -> fallback opts
                        (asked, announcedHere) <- case NonEmpty.nonEmpty mine of
                          Nothing -> pure (chooser, Nothing)
                          Just (only :| []) | not neither -> pure (chooser, Just only)
                          Just opts -> do
                            answering <- Players.answering (Resolution.controller resolution) (Resolution.source resolution) chooser
                            gs2 <- State.get
                            let ask asked = (,) asked . filtered opts <$> Game.choose (Prompt.ChooseClause (Decide.deciderFor asked gs2) asked (Resolution.resolving resolution) idx Nothing opts neither made)
                            maybe (pure (chooser, Nothing)) ask answering
                        -- CR 101.4: before the next seat is asked anything.
                        chose <- case announcedHere >>= choosing of
                          Just effect
                            | several -> Common.announcing gs (told made) (Resolve.Effect.announceWith runSubgame (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution) effect) [Map.insert Binding.facingPlayers (Set.singleton (Recipient.ToPlayer chooser)) (Resolution.legal resolution)]
                          _ -> pure []
                        pure
                          ( made |> (asked, announcedHere, foldMap ChosenAhead.picked chose),
                            maybe answers (\branch -> Map.insert chooser (Set.singleton branch) answers) announcedHere,
                            maybe ahead (\branch -> Map.insertWith (flip (<>)) branch (foldMap ChosenAhead.answers chose) ahead) announcedHere
                          )
                    )
                    (Seq.empty, Map.empty, Map.empty)
                    choosers
            answer memo (Map.insert key memo picked)

-- What the seats that announced this branch already chose for it (chosenBranch).
chosenAhead :: ClauseIndex.ClauseIndex -> Clause.Clause card ability -> Map.Map ClauseIndex.ClauseIndex AnnouncedBranches.AnnouncedBranches -> [Response.Response]
chosenAhead cIdx clause picked = Maybe.fromMaybe [] $ do
  orElse <- Clause.orElse clause
  memo <- Map.lookup (NonEmpty.head (orElseLimbs cIdx orElse)) picked
  Map.lookup cIdx (AnnouncedBranches.ahead memo)

-- CR 603.5 / 118.12: does this branch of a CR 608.2d pair carry a decline of
-- its own, put to the pair's chooser? A cost another clause offers
-- (PayGate.offeredAt) is not this branch's to decline.
declinesAlone :: PlayerRef.PlayerRef -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
declinesAlone chooser limb = case Clause.optionality limb of
  Optionality.Optional asker _ | asker == chooser -> True
  _ -> case Clause.payGate limb of
    Just gate -> gatesOnPayment chooser gate && PayGate.obligation gate == PayObligation.Optional
    Nothing -> False

-- CR 118.12: does this branch happen only for a seat that pays its own cost,
-- offered here and to the pair's chooser?
gatesOnPayment :: PlayerRef.PlayerRef -> PayGate.PayGate -> Bool
gatesOnPayment chooser gate =
  PayGate.payer gate == chooser
    && Maybe.isNothing (PayGate.offeredAt gate)
    && case PayGate.branch gate of
      PayBranch.IfPaid _ -> True
      _ -> False

-- CR 608.2d's group, in printed order (CR 608.2c). The head is the ordinal the
-- group's answer is filed under, which every limb must compute alike.
-- Parun.CardSpec's cardBranchesAreAsymmetric keeps a clause naming itself out
-- of card data.
orElseLimbs :: ClauseIndex.ClauseIndex -> OrElse.OrElse -> NonEmpty.NonEmpty ClauseIndex.ClauseIndex
orElseLimbs cIdx orElse = NonEmpty.sort (cIdx :| Set.toList (Set.delete cIdx (OrElse.siblings orElse)))

-- CR 608.2e: fold a mode's clauses in printed order (CR 608.2c), running each
-- ACTION as one event. A clause is its own action, except a CR 608.2d group
-- whose every limb is one plain instruction: that is one sentence, so its
-- branches are processed inside one Event.simultaneously / Event.together
-- bracket. the-pit-s-tokens-enter-as-one-event-so-kambal-copies-both-opponents
-- proves the event half; no pool card observes the Event.together half
-- (CR 613.7m).
--
-- No drain follows the bracket: a limb putting a land would leave Land
-- Equilibrium's sacrifice (Resolve.Effect.runEntryEffects) for the next
-- instruction's; no plain group in data/cards/ (2026-12-23) puts one.
-- Common.observeAction runs because CR 608.2f makes the group one action, and
-- Trigger.fileBoards runs after the bracket, inside which each limb's own
-- filing falls. Unproven: Essence Filter destroying Control Magic gives it
-- something to see, but its group is the spell's last action.
--
-- Plain means mandatory and unconditional, with no cost paid on resolution and
-- no "If you do" (CR 118.12). A limb of several instructions is several
-- actions, and a villainous pair is performed seat by seat (CR 701.55d), so
-- neither is bracketed.
foldActions :: Settle.Settle -> (acc -> (ClauseIndex.ClauseIndex, Clause.Clause card ability) -> Game.Type.Game acc) -> acc -> [(ClauseIndex.ClauseIndex, Clause.Clause card ability)] -> Game.Type.Game acc
foldActions settle step =
  let go acc clauses = case clauses of
        [] -> pure acc
        (cIdx, clause) : _
          | Just orElse <- Clause.orElse clause,
            not (OrElse.villainous orElse),
            let limbs = NonEmpty.toList (orElseLimbs cIdx orElse)
                (action, rest) = List.splitAt (Foldable.length limbs) clauses,
            fmap fst action == limbs,
            Foldable.all (plainLimb . snd) action -> do
              acc2 <- Event.simultaneously (Event.together (Foldable.foldlM step acc action)) <* Common.observeAction settle Nothing <* State.modify' Trigger.fileBoards
              go acc2 rest
        next : rest -> step acc next >>= (\x -> go x rest)
   in go

plainLimb :: Clause.Clause card ability -> Bool
plainLimb limb =
  Maybe.isNothing (Clause.ifTaken limb)
    && Maybe.isNothing (Clause.condition limb)
    && Maybe.isNothing (Clause.payGate limb)
    && Foldable.length (Clause.effects limb) == 1
    && case Clause.optionality limb of
      Optionality.Mandatory -> True
      Optionality.Optional _ _ -> False

foldActions_ :: Settle.Settle -> (acc -> (ClauseIndex.ClauseIndex, Clause.Clause card ability) -> Game.Type.Game acc) -> acc -> [(ClauseIndex.ClauseIndex, Clause.Clause card ability)] -> Game.Type.Game ()
foldActions_ settle step acc = Monad.void . foldActions settle step acc

-- CR 701.55a: is this clause half of a villainous pair not yet performed?
-- `villainousPass`'s callers file an empty answer map under the pair's ordinal,
-- so the sibling's arrival answers Nothing here and chosenBranch's memo skips
-- it.
facedVillainously :: Map.Map ClauseIndex.ClauseIndex AnnouncedBranches.AnnouncedBranches -> ClauseIndex.ClauseIndex -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe (OrElse.OrElse, NonEmpty.NonEmpty ClauseIndex.ClauseIndex)
facedVillainously picked cIdx clause = case Clause.orElse clause of
  Just orElse
    | OrElse.villainous orElse,
      let limbs = orElseLimbs cIdx orElse,
      Map.notMember (NonEmpty.head limbs) picked ->
        Just (orElse, limbs)
  _ -> Nothing

-- The slots a villainous pair's limbs bind, villainousPass's scope.
limbSlots :: (Foldable.Foldable f) => [(ClauseIndex.ClauseIndex, Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> f ClauseIndex.ClauseIndex -> Set.Set SlotName.SlotName
limbSlots indexedClauses = foldMap (\limb -> foldMap (definedSlots . Foldable.toList . Clause.effects) (lookup limb indexedClauses))

-- CR 701.55d, an exception to rule 608.2e: one seat's whole option is performed
-- before the next seat is asked. The seats are named once, in APNAP order, as
-- the process begins.
--
-- CR 701.55b: both limbs are always offered, however impossible
-- (data/scenarios/resolve's "Great Intelligence's Plan still offers"). An
-- answer not on offer takes the first.
--
-- The seat is bound under Binding.facingPlayers before its limb runs, and the
-- limb's gate and "may" re-read the bindings after that.
--
-- CR 701.55c: each seat's facing is proposed as WouldPerform, so a replacement
-- can make it several (Parun.ResolveSpec's "The Valeyard: an opponent faces the
-- choice twice").
--
-- CR 608.2f: under OrElse.forEach the whole process runs once per member
-- (hunted-by-the-family-is-faced-once-for-each-creature).
--
-- CR 608.2c: what a limb binds (`bound`) is scoped to each performance
-- (ensnared-by-the-mara-deals-no-damage-to-an-opponent-with-no-cards-to-exile,
-- ensnared-by-the-mara-offers-no-second-cast-of-bob-s-card-when-carol-exiles-none).
villainousPass :: Resolution.Resolution -> ModeIndex.ModeIndex -> OrElse.OrElse -> NonEmpty.NonEmpty ClauseIndex.ClauseIndex -> Set.Set SlotName.SlotName -> (ClauseIndex.ClauseIndex -> Set.Set PlayerId.PlayerId -> acc -> Game.Type.Game acc) -> acc -> Game.Type.Game acc
villainousPass resolution idx orElse limbs bound performLimb acc0 = do
  gs0 <- State.get
  let -- CR 800.4g: another player makes the choice of one who has left, who
      -- still faces it
      -- (cr-800-4g-the-player-making-a-dead-player-s-villainous-choice-sacrifices-nothing).
      face member chooser (acc, made) =
        Players.answering (Resolution.controller resolution) (Resolution.source resolution) chooser >>= maybe (pure (acc, made)) (faceAsking member chooser (acc, made))
      faceAsking member chooser (acc, made) asked = do
        gs1 <- State.get
        -- CR 701.55a: no "neither".
        answered <- Game.choose (Prompt.ChooseClause (Decide.deciderFor asked gs1) asked (Resolution.resolving resolution) idx member limbs False made)
        let chosen = case answered of
              Just branch | Foldable.elem branch limbs -> branch
              _ -> NonEmpty.head limbs
        State.modify' (bindPlayersSlot (Resolution.resolving resolution) Binding.facingPlayers (Set.singleton chooser))
        performed <- Common.scopedRun (Resolution.resolving resolution) bound gs0 (performLimb chosen (Set.singleton chooser) acc)
        pure (performed, made |> (asked, Just chosen, Set.empty))
      -- Every seat `chooser` names, in turn.
      instruct member legalHere acc = do
        gs <- State.get
        Foldable.foldlM
          ( \seat chooser -> do
              outcome <- Event.applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.FaceVillainousChoice Nothing chooser 1)
              let times = maybe 0 (Natural.toIntSaturating . snd) (outcome >>= Replacement.asPerformed PlayerInstruction.FaceVillainousChoice)
              Foldable.foldlM (\faced _ -> face member chooser faced) seat (List.replicate times ())
          )
          acc
          (Common.apnapDecidersOf (OrElse.chooser orElse) (resolution {Resolution.legal = legalHere}) gs)
      bindMember slot member gs = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.insert slot (Binding.toRecipients (Set.singleton member)) (Object.bindings o)}) (Resolution.resolving resolution) (GameState.objects gs)}
   in -- CR 101.4b: each seat is told the choices made before its own, proved by the
      -- scenario hunted-by-the-family-tells-each-chooser-which-creature-is-meant.
      fmap fst $ case OrElse.forEach orElse of
        Nothing -> instruct Nothing (Resolution.legal resolution) (acc0, Seq.empty)
        Just (OrElseLoop.MkOrElseLoop members slot) -> do
          swept <- State.gets (\gs -> Common.objectRefRecipients resolution gs (ObjectRef.InSlot members))
          ordered <- Common.forEachOrder (Resolution.resolving resolution) (Resolution.source resolution) Nothing (const (Just (Resolution.controller resolution))) swept
          Foldable.foldlM
            ( \acc member -> do
                State.modify' (bindMember slot member)
                instruct (Just member) (Map.insert slot (Set.singleton member) (Resolution.legal resolution)) acc
            )
            (acc0, Seq.empty)
            ordered

-- CR 603.5 / 608.2d: does this clause's instruction list happen at all? An
-- optional one is asked of the Optionality's PlayerRef as the effect is
-- applied, in APNAP order. "Unless a player has" asks every seat:
-- docs/decisions/whether-unless-a-player-has-it-deal-damage-asks-every-player.md.
-- Only MayPass.UntilAccepted ends the asking early.
--
-- ALL the asks BEFORE any effect runs (CR 608.2e), outside MayPass.SeatBySeat
-- (mayPass). `prior` is the answers earlier seats gave, and the result appends
-- this call's.
--
-- The seats that ACCEPTED are bound under Binding.mayPlayers, and the clause
-- happens when anybody accepted. `announced` narrows the asked seats to those
-- that announced THIS branch (chosenBranch); `committed` seats accept unasked.
--
-- An inert clause is not asked about (clauseIsInert). Binding.mayPlayers is
-- added to `bound` for that test alone: without it a clause whose only read is
-- its own accepters would be judged inert.
--
-- Nor is an impossible one (CR 608.2d; Parun.ResolveSpec's "Tweeze's discard is
-- not offered"), asked again per seat with that seat alone as the accepter
-- (data/scenarios/ante's Rebirth scenario).
--
-- `couldnt` marks the "[do something]" of an "If you can't", a cost (CR 118.12)
-- that CR 118.3 forbids starting where it cannot be paid in full, so even a
-- mandatory one is not exercised where impossible.
--
-- A departed seat has another player answer for it (CR 800.4g;
-- cr-800-4g-the-controller-picks-who-takes-over-pandemonium-s-may). Not where
-- `cost`, the "[do something]" of an "If they do": CR 800.4f leaves it unpaid
-- (cr-800-4f-shakedown-heavy-s-may-is-a-cost-no-one-pays-for-a-dead-player).
exercises :: Bool -> Bool -> Resolution.Resolution -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> Set.Set SlotName.SlotName -> Maybe (Set.Set PlayerId.PlayerId) -> Set.Set PlayerId.PlayerId -> Seq.Seq (PlayerId.PlayerId, OptionalDecision.OptionalDecision) -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game (Bool, Seq.Seq (PlayerId.PlayerId, OptionalDecision.OptionalDecision))
exercises couldnt cost resolution idx cIdx bound announced committed prior clause = do
  let asked = if couldnt then Feasibility.AsCost else Feasibility.AsOption
  impossible <- State.gets (\gs -> Common.clauseIsImpossible asked resolution gs clause)
  case Clause.optionality clause of
    Optionality.Mandatory -> pure (not (couldnt && impossible), prior)
    Optionality.Optional asker pass
      | impossible || clauseIsInert (Set.insert Binding.mayPlayers bound) (Resolution.legal resolution) clause -> pure (False, prior)
      | otherwise -> do
          gs <- State.get
          let -- CR 608.2d, per seat: a seat for whom this clause, read with that
              -- seat alone as its accepter, would do nothing is not asked. A
              -- committed seat has already answered.
              able pid =
                Set.member pid committed
                  || (not cost || Foldable.elem pid (Game.stillPlaying gs))
                    && not (Common.clauseIsImpossibleFor Binding.mayPlayers pid asked resolution gs clause)
          -- CR 101.4b: each seat is told the answers the seats before it gave.
          (answers, accepted) <-
            Foldable.foldlM
              ( \(made, acceptedIn) pid ->
                  if pass == MayPass.UntilAccepted && not (Set.null acceptedIn)
                    then pure (made, acceptedIn)
                    else do
                      (who, decision) <-
                        if Set.member pid committed
                          then pure (pid, OptionalDecision.Exercises)
                          else do
                            answering <- Players.answering (Resolution.controller resolution) (Resolution.source resolution) pid
                            gs1 <- State.get
                            let ask who = (,) who <$> Game.choose (Prompt.ChooseOptional (Decide.deciderFor who gs1) who (Resolution.resolving resolution) idx cIdx made)
                            maybe (pure (pid, OptionalDecision.Declines)) ask answering
                      pure (made |> (who, decision), if decision == OptionalDecision.Exercises then Set.insert pid acceptedIn else acceptedIn)
              )
              (prior, Set.empty)
              (filter able (Common.announcedOnly announced (Common.apnapDecidersOf asker resolution gs)))
          State.modify' (bindPlayersSlot (Resolution.resolving resolution) Binding.mayPlayers accepted)
          pure (not (Set.null accepted), answers)

-- CR 118.12 / 608.2c: a clause's printed "may" (`ask`) and its cost paid on
-- resolution (`offer`), in printed order, each passed the value it leaves when
-- not run.
--
-- A clause carrying both offers the cost first and asks the "may" only on the
-- branch the answer admits: Wandering Archaic's "they may pay {2}. If they
-- don't, you may copy that spell" (wandering-archaic-*).
mayAndGate :: Clause.Clause card ability -> Game.Type.Game (Bool, m) -> m -> Game.Type.Game (Bool, g) -> g -> Game.Type.Game (Bool, m, Bool, g)
mayAndGate clause ask unasked offer unoffered = case (Clause.payGate clause, Clause.optionality clause) of
  (Just _, Optionality.Optional _ _) -> do
    (opened, g) <- offer
    (taken, m) <- if opened then ask else pure (False, unasked)
    pure (taken, m, opened && taken, g)
  _ -> do
    (taken, m) <- ask
    (admitted, g) <- if taken then offer else pure (False, unoffered)
    pure (taken, m, admitted, g)

-- CR 101.4 / 608.2e: put a clause's "may" to its seats and carry the clause
-- out, once over `announced` unless SeatBySeat.
--
-- Under MayPass.SeatBySeat a ruling sets CR 608.2e's order aside and each seat
-- answers and acts before the next is asked (Círdan the Shipwright's of
-- 2023-06-16), so `attempt` runs once per seat, `thoseWhoMay` holding that seat
-- alone while it runs, and the union of the accepting seats afterwards
-- (Parun.VoteSpec's "each seat with no votes decides"); no card reads the
-- union.
--
-- CR 608.2c: what the clause binds is scoped to each seat's run, so a seat that
-- finds nothing acts on nothing
-- (rootweaver-druid-leaves-bob-s-stranded-lands-alone-when-carol-finds-nothing).
mayPass :: Resolution.Resolution -> Maybe (Set.Set PlayerId.PlayerId) -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> (Maybe (Set.Set PlayerId.PlayerId) -> Seq.Seq (PlayerId.PlayerId, OptionalDecision.OptionalDecision) -> acc -> Game.Type.Game (acc, Seq.Seq (PlayerId.PlayerId, OptionalDecision.OptionalDecision), Bool)) -> acc -> Game.Type.Game acc
mayPass resolution announced clause attempt acc0 = case Clause.optionality clause of
  Optionality.Optional asker MayPass.SeatBySeat -> do
    gs <- State.get
    let seats = Common.announcedOnly announced (Common.apnapDecidersOf asker resolution gs)
        scoped = Common.scopedRun (Resolution.resolving resolution) (definedSlots (Foldable.toList (Clause.effects clause))) gs
    (acc, _, accepted) <-
      Foldable.foldlM
        ( \(accIn, made, acceptedIn) pid -> do
            (accOut, made2, took) <- scoped (attempt (Just (Set.singleton pid)) made accIn)
            pure (accOut, made2, if took then Set.insert pid acceptedIn else acceptedIn)
        )
        (acc0, Seq.empty, Set.empty)
        seats
    State.modify' (bindPlayersSlot (Resolution.resolving resolution) Binding.mayPlayers accepted)
    pure acc
  _ -> do
    (acc, _, _) <- attempt announced Seq.empty acc0
    pure acc

-- CR 608.2b / 603.5: can this clause's answer not matter? Only when every
-- effect reads a slot and every slot it reads is illegal or unfilled.
-- Deliberately conservative: an effect reading NO slot, or one surviving
-- recipient among several, keeps the prompt.
--
-- slotsAreExhaustive says whether slotsOf is the WHOLE of what an effect reads;
-- no test observes that conjunct.
--
-- A TARGET slot is dead once CR 608.2b has emptied it, any other only when
-- nothing has bound it, so both maps are needed: `legal` alone would silently
-- decline Midnight Tilling's return. An EMPTY clause is not inert.
clauseIsInert :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsInert bound legal clause =
  let effects = Foldable.toList (Clause.effects clause)
      dead name = case Map.lookup name legal of
        Just recipients -> Set.null recipients
        Nothing -> not (Set.member name bound)
      inert effect =
        let names = Map.keysSet (Slots.slotsOf effect)
         in Slots.slotsAreExhaustive effect && not (Set.null names) && Foldable.all dead names
   in not (Foldable.null effects) && Foldable.all inert effects

-- CR 118.12: does this clause's instruction list happen, given the cost paid on
-- resolution it may state? Keyed on the ANSWER, never on the board afterwards.
--
-- PER PLAYER (CR 118.12a): the seats PayGate.branch SELECTS are bound under
-- Binding.gatePlayers, and the clause happens when it selected anybody.
-- PayBranch.IfNonePaid ("unless ANY player pays") alone is read over the whole
-- table (Parun.ResolveSpec's "bob alone pays, so alice does not search"). A
-- payer reference naming NOBODY selects nobody.
--
-- A named payer who has LEFT (CR 800.4f) or CANNOT pay (CR 118.3) is not asked
-- and has not paid; nor has one whose payment came back Unpaid, though that is
-- no no-op on the BOARD (Cost.reverseIllegal).
--
-- The cost is paid AGAINST `source`, not the resolving stack object
-- (CR 113.7a). `committed` seats pay if they can and are not asked again.
--
-- ONE offer per payment: a second clause hanging off the same cost names the
-- first (PayGate.offeredAt) and reuses `answers`, keyed on the offering
-- clause's ordinal; one naming an offer never made makes it. A chosen X is
-- named once per offer, before it (Common.chooseGateX).
--
-- `legalAt` is asked as the offer is made, so the payer may be a player an
-- earlier clause chose (CR 608.2c). No test observes it on a spell's clauses or
-- a villainous limb's.
--
-- `act` carries the clause out, run here where clauseRunsWithOffer says.
payGateAdmits :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> (GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)) -> Maybe (Set.Set PlayerId.PlayerId) -> Set.Set PlayerId.PlayerId -> Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural)) -> Game.Type.Game () -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game (Bool, Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural)))
payGateAdmits runSubgame resolving source controller idx cIdx legalAt announced committed answers act clause = case Clause.payGate clause of
  Nothing -> pure (True, answers)
  Just gate -> do
    let offerAt = Maybe.fromMaybe cIdx (PayGate.offeredAt gate)
        selectedBy = Common.branchSelects (PayGate.branch gate)
        stamp asked = State.modify' (bindPlayersSlot resolving Binding.gatePlayers (selectedBy asked))
        perform asked = stamp asked *> Monad.unless (Set.null (selectedBy asked)) act
        effects = Foldable.toList (Clause.effects clause)
        here = clauseRunsWithOffer clause
        consequence = Common.consequenceOf False True (Resolve.Effect.announceWith runSubgame resolving source controller) gate effects perform
    (asked, answers2) <- case Map.lookup offerAt answers of
      Just recorded -> (recorded, answers) <$ (if here then perform recorded else stamp recorded)
      Nothing -> do
        legal <- State.gets legalAt
        let resolution = Resolution.MkResolution {Resolution.resolving = resolving, Resolution.source = source, Resolution.controller = controller, Resolution.legal = legal}
        Common.chooseGateX resolution gate
        recorded <- Resolve.Effect.payGatePaid runSubgame resolution (PayOffer.AtClause idx cIdx) announced committed (if here then Just consequence else Nothing) gate
        Monad.unless here (stamp recorded)
        pure (recorded, Map.insert offerAt recorded answers)
    pure (not (Set.null (selectedBy asked)), answers2)

-- Whether payGateAdmits carries this clause out itself: in the event of the
-- payments (Common.joinsPayments), or from what each player chose with their
-- answer (Common.announces). Never beside a "may", which is asked after the
-- payment (mayAndGate).
clauseRunsWithOffer :: Clause.Clause card ability -> Bool
clauseRunsWithOffer clause =
  Clause.optionality clause == Optionality.Mandatory
    && Foldable.any (\gate -> Common.joinsPayments False gate (Foldable.toList (Clause.effects clause)) || Common.announces gate (Foldable.toList (Clause.effects clause))) (Clause.payGate clause)

-- Only for a path that cannot reach a PlaySubgame.
resolveModes :: ObjectId.ObjectId -> ObjectId.ObjectId -> [(ModeInstance.ModeInstance, Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> Game.Type.Game ()
resolveModes = resolveModesWith Common.noSubgame

-- CR 608: resolve an activated ability. The effect SOURCE is the source
-- permanent (CR 113.7a), not the ability object. The ability then ceases
-- (CR 608.2n).
resolveAbilityWith :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
resolveAbilityWith runSubgame abilId srcId ability = do
  gs <- State.get
  case Game.lookupObject abilId gs of
    Nothing -> pure ()
    Just obj -> do
      let chosen = Binding.modesOf (Object.bindings obj)
      resolveModesWith runSubgame abilId srcId (Modal.chosenModes chosen (ActivatedAbility.modal ability))
      -- CR 702.122e: "becomes crewed" is this ability's resolution, so the
      -- marker is written here, not at the payment. A case on a rule-702
      -- KEYWORD, not on an effect's identity.
      --
      -- The crew rides on the event, so an intervening "if" reads only the
      -- activation that caused the trigger (data/scenarios/crew's CR 702.122e
      -- scenarios). Read off the `obj` this resolution opened with:
      -- resolveModesWith ends with CR 608.2n's cease, so a fresh lookup answers
      -- Nothing.
      case ActivatedAbility.keyword ability of
        Just (Keyword.Crew _) ->
          State.modify'
            ( Event.recordEvent
                ( GameEvent.BecameCrewed
                    Crewing.MkCrewing
                      { Crewing.vehicle = srcId,
                        Crewing.crewedBy = crewersOf obj
                      }
                )
            )
        _ -> pure ()

-- CR 702.122b: the creatures that paid a crew ability's cost.
crewersOf :: Object.Object -> Set.Set ObjectId.ObjectId
crewersOf obj =
  Set.fromList
    ( Maybe.mapMaybe
        Recipient.objectOf
        (Set.toList (Maybe.fromMaybe Set.empty (Map.lookup Binding.tappedForTotalPower (Binding.targetsOf (Object.bindings obj)))))
    )

-- CR 608.2c: the LIVE bindings off the stack object, so a slot an earlier
-- effect DEFINED is visible to a later one. `obj` is the object as resolution
-- began, the fallback.
--
-- A wish cast INSIDE a subgame may take the very spell that is resolving
-- (CR 730.4, 730.5), whose object Parun.Engine.Setup.applyCrossings deletes
-- before the resolution resumes. What it bound meanwhile is in
-- GameState.detachedBindings, which takes precedence over the snapshot.
liveBindings :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
liveBindings obj oid gs =
  let -- Snapshots.stackArchive ahead of the pre-fold snapshot, and only for the
      -- object's OWN departure: a spell that moved ITSELF (CR 201.5) had its
      -- bindings filed as of the move, while `obj` cannot hold a slot a clause
      -- defined since. Slots.resolvingBindings has the same preference.
      departed = maybe (Object.bindings obj) Object.bindings (Map.lookup oid (Snapshots.stackArchive (GameState.snapshots gs)))
   in case Game.lookupObject oid gs of
        Just live -> Object.bindings live
        Nothing -> Map.union (Map.findWithDefault Map.empty oid (GameState.detachedBindings gs)) departed

-- Written even when EMPTY, so a branch nobody took leaves the previous clause's
-- answer unreadable rather than standing.
bindPlayersSlot :: ObjectId.ObjectId -> SlotName.SlotName -> Set.Set PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
bindPlayersSlot holder slot players gs =
  let put obj = obj {Object.bindings = Map.insert slot (Binding.toPlayers players) (Object.bindings obj)}
   in gs {GameState.objects = Map.adjust put holder (GameState.objects gs)}
