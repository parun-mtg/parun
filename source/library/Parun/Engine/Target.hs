{-# LANGUAGE Safe #-}

module Parun.Engine.Target where

import Control.Monad ((<=<))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Modal as Modal.Engine
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.TargetRestriction as TargetRestriction
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.DivisionBound as DivisionBound
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeChoice as ModeChoice
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpponentPurpose as OpponentPurpose
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.Pile as Pile
import qualified Parun.Types.PileDraw as PileDraw
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Together as Together
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Tracker as Tracker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Untargetable as Untargetable
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- CR 115: a target slot's legal recipients -- the set the slot itself admits
-- (admittedRecipients), less every candidate rule 702 forbids TARGETING
-- (targetable), every one a CR 101.2 prohibition forbids to `kind`
-- (Parun.Engine.TargetRestriction, or resolved onto a player), CR 115.5's one
-- candidate, and every one outside the perspective's range of influence (CR
-- 801.4, inRangeGiven).
--
-- `kind` is CR 115.1's kind of the spell or ability being aimed. It is not read
-- off `source`, which is the spell object both for a spell and for a triggered
-- ability of that spell (Elder Deep-Fiend), so every caller names it
-- (the scenarios named dense-foliage-*, every road but CR 707.10d's and CR
-- 707.10e's, Resolve.Slots.copyRetargets).
--
-- CR 115.5 is subtracted HERE and not in admittedGiven because it is a
-- TARGETING rule: what an enchant slot admits (CR 303.4c,
-- Sba.stillLegalEnchant) asks none. Its gate is "on the stack": a permanent's
-- activated ability passes the source PERMANENT, so Prodigal Sorcerer may still
-- ping itself.
--
-- An ability targeting ITSELF is excluded EARLIER: Activate.activateAbility and
-- TriggerPlacement.placeBorne choose its targets against the snapshot bound BEFORE
-- minting it. Do not "tidy" that snapshot on its own: `source` here is the
-- permanent, so a post-mint caller would offer the ability itself.
-- Resolve.Common's re-aims (CR 115.7, 707.10c) are post-mint and subtract it
-- themselves (withoutItself). (data/scenarios/target's "CR 602.2a/115.5 Adric's
-- ability is not offered its own object among the abilities it may counter")
--
-- Two SEPARATE frames. `source` is the object the targeting is relative to, the
-- spell at cast and the source permanent for an ability; it frames the printed
-- "another" through Not IsSource. `perspective` is CR 109.5's "you", the
-- ability's CONTROLLER even where somebody else announces the slot
-- (TargetSlot.chooser; CR 702.11b). It is supplied, not derived from `source`,
-- whose controller is Nothing once it leaves, which would fizzle its ability at
-- CR 608.2b's re-check. Nothing leaves a player-referencing filter vacuously
-- False.
--
-- NO SLOT BINDINGS: a caller with a slot-scoped pool (ZoneScope.InSlot) must
-- use legalRecipientsGiven directly.
--
-- The slot stands for every target requirement the spell or ability has
-- (requirementsOf).
legalRecipients :: StackObjectKind.StackObjectKind -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> Set.Set Recipient.Recipient
legalRecipients kind perspective source slot gs =
  legalRecipientsGiven kind Nothing [slot] (wholePools gs) perspective False Map.empty (Game.acquisitionOf source gs) source slot

-- CR 115.1: every target requirement a spell or ability could have, in every
-- mode, beside `extra` (CR 303.4a's enchant slot), which
-- Parun.Engine.TargetRestriction.canTargetOnlyMatching asks about. A list,
-- since two modes may name their slots alike.
requirementsOf :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Modal.Modal card ability -> [TargetSlot.TargetSlot]
requirementsOf extra modal = Map.elems extra <> Foldable.concatMap (Map.elems . Mode.targetSlots) (Modal.modes modal)

-- The same set given the Pools of a board the CALLER has already walked, so an
-- ENUMERATION takes one projection, one control-grant walk and one set of base
-- pools. Every field stays a THUNK: `sourceView` below must not become strict.
--
-- `bindings` is the ANNOUNCEMENT's whole binding environment: what its other
-- slots hold, which a ZoneScope.InSlot pool is resolved against (see
-- graveyardRecipients), and the NUMBERS it holds -- CR 603.2's event amount and
-- CR 601.2b's X alike -- which a CR 202.3 computed bound reads (see
-- slotContext).
--
-- `unannounced` is CR 700.2a's fillability gate saying it is asking ahead of
-- the announcement, and the only thing it changes is that a computed bound
-- reading a number the seed cannot supply states no bound rather than an
-- unmeetable one (Filter.boundUnannounced), as does a filter reading an X the
-- seed does not hold (Filter.xUnannounced). False at CR 601.2c and CR 608.2b,
-- where the announcement answers it and such a bound is vacuously False.
legalRecipientsGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient
legalRecipientsGiven kind reader requirements pools perspective unannounced bindings acquisition source slot =
  Set.fromDistinctAscList (legalRecipientListGiven kind reader requirements pools perspective unannounced bindings acquisition source slot)

-- The same recipients ascending, as a LAZY list: fillableModesGiven asks only
-- whether a slot's floor is met, and stops at the floor's last recipient.
legalRecipientListGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> [Recipient.Recipient]
legalRecipientListGiven kind reader requirements pools perspective unannounced bindings acquisition source slot =
  -- The SAME thunk both halves read, so the whole-board projection is taken at
  -- most once per slot, and once per enumeration when `pools` is shared.
  let Snapshot.MkSnapshot {Snapshot.state = gs, Snapshot.projected = pcs, Snapshot.grants = grants} = board pools
      -- CR 115.5's gate, hoisted: one scan of the stack per slot.
      sourceOnStack = Foldable.elem source (Game.allStacks gs)
      -- CR 702.11d's "from [quality] sources": the SOURCE's characteristics,
      -- `source` being the spell itself or an ability's CR 113.7 source. A
      -- THUNK, so a slot with no "hexproof from" candidate pays for neither the
      -- view nor the control-grant walk.
      --
      -- A gone source answers from its last known information (CR 113.7a,
      -- 608.2b), in the zone it left, so "permanents with corruption counters"
      -- names a dead one (CR 109.2). The scenarios with "gone" in their names
      -- prove each reader this view feeds.
      sourceView = Maybe.fromMaybe (Projection.viewOfObjectGiven pcs grants source gs) (Count.orLastZoned (Projection.fullViewGiven pcs grants gs) gs source)
      -- CR 202.3e / 601.2b: ahead of its X, a spell is asked at every mana
      -- value the X could give it, so a protection reading one refuses only a
      -- recipient no X reaches
      -- (detonate-is-offered-where-only-its-announced-x-escapes-rebbec).
      sourceViews
        | unannounced,
          kind == StackObjectKind.Spell,
          Maybe.isNothing (Binding.amountOf Binding.variableX (bindings <> foldMap Object.bindings (Game.lookupObject source gs))) =
            PlayerEffect.proposedViews sourceView (aimedQualities pcs gs) source VariableChoice.Announced gs
        | otherwise = [sourceView]
      -- An ability's controller is its own and not its source's (CR 113.8), so
      -- "abilities your opponents control" is asked of `perspective`
      -- (data/scenarios' Shielding Plax case, "lets your ability resolve once
      -- an opponent takes its source"). "Abilities from sources your opponents
      -- control" reads the same
      -- (docs/decisions/whose-ability-from-sources-your-opponents-control-names.md).
      aimerView = sourceView {Filter.controller = perspective}
      rowsOf = Snapshot.playerRowsOf (board pools)
      -- CR 801.4's range, split from CR 109.5's "you": nobody's for a planar
      -- source (CR 801.18), which hexproof's `perspective` below still reads.
      reach = perspective >>= \you -> Plane.rangePerspective source you gs
      keep recipient =
        not (sourceOnStack && Recipient.objectOf recipient == Just source)
          && Foldable.all (\you -> inRangeGiven grants you recipient gs) reach
          && Foldable.any (\view -> targetable kind pcs rowsOf perspective source view gs recipient) sourceViews
          && not (Foldable.any stopped (Recipient.objectOf recipient))
          && Foldable.all (\only -> maybe False (\oid -> Set.member oid only) (Recipient.objectOf recipient)) confined
          && not (Foldable.any (\you -> Set.member you (crimeless pools) && wouldBeCrime you recipient gs) perspective)
      -- CR 601.2c: an offered cast's own "targeting that spell"
      -- (OfferCast.targeting;
      -- ring-out-leaves-the-library-to-counter-the-sol-ring-and-no-other-spell).
      confined = Monad.guard (kind == StackObjectKind.Spell) *> Scratch.offeredTargets (GameState.scratch gs)
      -- CR 101.2's printed prohibitions, asked of `kind` rather than of
      -- `source`: Dense Foliage stops a spell and not a triggered ability whose
      -- source is that spell.
      stopped oid =
        TargetRestriction.stops pcs grants (targetRestrictionRows pools) kind requirements aimerView oid gs
          || bannedByPlayer oid
      -- The same prohibition resolved onto a player rather than printed on a
      -- permanent (Autumn's Veil): the candidate's controller's rows, read
      -- live, so a creature they gained control of later is covered. Hoisted,
      -- so with no such row no candidate's controller is read.
      playerBans = filter (not . Foldable.null . snd) (fmap (\pid -> (pid, PlayerEffect.targetingRestrictions (rowsOf pid))) (Game.stillPlaying gs))
      bannedByPlayer oid =
        not (Foldable.null playerBans)
          && Foldable.any
            (\pid -> Foldable.any (\bans -> PlayerEffect.forbidsTargeting bans pid kind aimerView oid gs) (lookup pid playerBans))
            (Projection.controllerOfGiven grants oid gs)
   in filter keep (admittedListGiven reader pools perspective unannounced bindings acquisition source slot)

-- CR 801.5a: the recipients @chooser@ may name for an ability of @source@ --
-- those within their own range, which the controller's cut
-- (legalRecipientsGiven) does not reach. No range applies to a planar source
-- (CR 801.18, Plane.rangePerspective).
inChooserRange :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Set.Set Recipient.Recipient -> Set.Set Recipient.Recipient
inChooserRange source chooser gs =
  let grants = Projection.controlGrants gs
   in Set.filter (\r -> Foldable.all (\you -> inRangeGiven grants you r gs) (Plane.rangePerspective source chooser gs))

-- CR 801.2: is this recipient within @you@'s range of influence -- a player
-- within range, an object Projection.objectInRangeGiven admits, or a tracker?
inRangeGiven :: [Projection.ControlGrant] -> PlayerId.PlayerId -> Recipient.Recipient -> GameState.GameState -> Bool
inRangeGiven grants you recipient gs = case (Recipient.playerOf recipient, Recipient.objectOf recipient) of
  (Just pid, _) -> Game.inRangeOf you pid gs
  (Nothing, Just oid) -> Projection.objectInRangeGiven grants you oid gs
  -- A designation is reached through the player who has it; day and night are in
  -- everyone's range
  -- (docs/decisions/which-designations-are-gameplay-trackers.md).
  (Nothing, Nothing) -> Foldable.all (\pid -> Game.inRangeOf you pid gs) (Recipient.trackerOf recipient >>= \tracker -> trackerHolder tracker gs)

-- CR 115.1 / CR 303.4c / CR 701.3a: the recipients the SLOT itself admits: its
-- Pool's candidates narrowed by its Filter. Rule 702's targeting restrictions
-- are NOT applied: shroud (CR 702.18) and hexproof (CR 702.11) forbid targeting
-- but not attachment, where protection states both (CR 702.16b, 702.16c). For
-- enchant slots, so no slot bindings.
admittedRecipients :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> Set.Set Recipient.Recipient
admittedRecipients perspective source slot gs =
  admittedGiven Nothing (wholePools gs) perspective False Map.empty (Game.acquisitionOf source gs) source slot

admittedGiven :: Maybe AbilityName.AbilityName -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient
admittedGiven reader pools perspective unannounced bindings acquisition source slot =
  Set.fromDistinctAscList (admittedListGiven reader pools perspective unannounced bindings acquisition source slot)

-- The same recipients ascending and lazily, legalRecipientListGiven's half.
--
-- A slot whose chooser's seat binding (SlotChooser.slot) the bindings do not
-- hold yet admits the union over every seat that could announce it
-- (chooserSeats): CR 601.2c's offer and every fillability gate ahead of it.
-- askChooser narrows it to the seat that does, and once stampChoosers has bound
-- that seat, CR 608.2b reads it alone.
admittedListGiven :: Maybe AbilityName.AbilityName -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> [Recipient.Recipient]
admittedListGiven reader pools perspective unannounced bindings acquisition source slot = case TargetSlot.chooser slot of
  Just (SlotChooser.MkSlotChooser who (Just bound))
    | not (Map.member bound bindings) ->
        let seats = foldMap (\you -> chooserSeats you source bindings (Just who) (Snapshot.state (board pools))) perspective
            bySeat seat = Set.fromDistinctAscList (admittedOnceGiven reader pools perspective unannounced (Map.insert bound (Binding.toPlayer seat) bindings) acquisition source slot)
         in Set.toAscList (foldMap bySeat seats)
  _ -> admittedOnceGiven reader pools perspective unannounced bindings acquisition source slot

admittedOnceGiven :: Maybe AbilityName.AbilityName -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> [Recipient.Recipient]
admittedOnceGiven reader pools perspective unannounced bindings acquisition source slot =
  let Snapshot.MkSnapshot {Snapshot.state = gs, Snapshot.projected = pcs, Snapshot.grants = grants} = board pools
      pool = TargetSlot.pool slot
      narrowing = TargetSlot.filter slot
      context = slotContext reader perspective unannounced bindings acquisition source (TargetSlot.amount slot) gs
      -- ONE whole-board projection and ONE control-grant walk, the CALLER's and
      -- shared by its whole enumeration. Sound because this is a pure function
      -- of one GameState (Projection.projectGiven). Thunks, so a slot that asks
      -- neither pays for neither.
      viewOf recipient = case recipient of
        -- CR 115.1: a player candidate is narrowed too ("target opponent").
        -- Object-shaped atoms are vacuously False against a player view.
        --
        -- Count.playerView rather than Filter.playerView, so that CR 120.1's
        -- "was this seat dealt damage this turn" is read off the board rather
        -- than going vacuously False. What a player is called is read here and
        -- nowhere else, a target being all a card asks it of (Stet, Draconic
        -- Proofreader).
        Recipient.ToPlayer pid -> Just (Count.playerView gs pid) {Filter.names = PlayerEffect.namesOf (Snapshot.playerRowsOf (board pools) pid) pid gs}
        Recipient.ToCreature oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        Recipient.ToPlaneswalker oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        Recipient.ToBattle oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        Recipient.ToObject oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        -- Unreachable: no pool holds a pile. piledOffer substitutes CR 406.4's
        -- piles into the OFFER after this narrowing.
        Recipient.ToPile _ -> Nothing
        -- Unreachable: `trackers` takes each past this narrowing.
        Recipient.ToTracker _ -> Nothing
      -- No Filter narrows a tracker (PermanentPartner.Trackers), and each sorts
      -- after every other recipient, so they follow what one admits.
      (trackers, narrowable) = List.partition (Maybe.isJust . Recipient.trackerOf) (Set.toAscList (basePoolGiven pools context (Binding.targetsOf bindings) pool))
      offered = do
        recipient <- narrowable
        Just view <- [viewOf recipient]
        pure (recipient, view)
      -- CR 109.5 / 115.1: a PLAYER candidate is judged through
      -- Count.bakePerspective, which bakes the board-shaped player atoms
      -- (Controls, CardsInZone, HasLife, ...) against that candidate first.
      isPlayerCandidate (recipient, _) = Maybe.isJust (Recipient.playerOf recipient)
      (players, objects) = List.partition isPlayerCandidate offered
      -- CR 608.2h: a bound object already gone answers IsControllerOfBound as
      -- it last existed:
      -- data/scenarios/lucy-maclean-copies-a-token-already-gone-but-not-for-its-last-controller.json
      objectView = Count.orLastKnown (\oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)) gs
      admitsPlayer f (recipient, view) = Foldable.any (\pid -> Filter.matches context view (Count.bakePerspective objectView context gs pid f)) (Recipient.playerOf recipient)
      -- Back to the offer's ascending order, which the partition broke.
      inOfferOrder kept = let keep = Set.fromList (fmap fst kept) in filter (\(recipient, _) -> Set.member recipient keep) offered
   in (<> trackers) . fmap fst $ case narrowing of
        Nothing -> offered
        -- CR 601.2c / 608.2b: an OfEachOtherCandidate operand compares against
        -- the rest of what the slot admits (Filter.amongCandidates), before
        -- CR 702's targeting restrictions cut it: Topple counts a hexproof
        -- creature. CR 801.11's range cut comes first: the spell sees nothing
        -- outside its controller's range, so neither does the comparison.
        Just f
          | Filter.comparesCandidates f ->
              let reach = perspective >>= \you -> Plane.rangePerspective source you gs
               in inOfferOrder (filter (admitsPlayer f) players <> Filter.amongCandidates context snd f (filter (\(recipient, _) -> Foldable.all (\you -> inRangeGiven grants you recipient gs) reach) objects))
          | otherwise -> inOfferOrder (filter (admitsPlayer f) players <> Filter.amongCandidates context snd f objects)

-- THE Filter.Context a target SLOT's own filter is matched against, at both of
-- CR 115's moments (CR 601.2c, CR 608.2b), shared with lastKnownAdmits so a
-- departed host is judged as a live candidate is. The one site that fills
-- Filter.slotAmount. The fields are thunks: a slot whose filter never names an
-- atom doesn't pay for it.
--
-- `reader` is the name of the ability announcing the slot (Filter.reader, CR
-- 607.5), and Nothing for a spell and an enchant slot, each of which reads as
-- the source's own.
slotContext :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> Maybe Quantity.Type.Quantity -> GameState.GameState -> Filter.Context
slotContext reader perspective unannounced bindings acquisition source amount gs =
  let -- CR 601.2c's chosen recipients alone; the amounts beside them go to
      -- boundAmounts instead.
      targets = Binding.targetsOf bindings
      -- Every slot-derived field, off the announcement's whole binding
      -- environment: CR 603.2's bindings for a triggered ability, the sibling
      -- slots the first pass answered, and any group a reflexive ability
      -- captured (CR 603.7c; nihiloor-steals-from-each-opponent).
      --
      -- Sibling slots are how "another target creature" is written (Fall of the
      -- Hammer's Not (IsBound "dealer")). legalSetsGiven's first pass leaves
      -- them unbound, so selectionLegal is where an announcement naming one
      -- creature twice is rejected (CR 601.2c).
      --
      -- A departed sibling TARGET answers from last known information, by Run
      -- Away Together's and Raise the Draugr's rulings.
      base = Projection.framedBySlots gs (Binding.recipientsBySlot targets bindings) framed
      framed =
        -- CR 607.5: the choices of the abilities `acquisition` names -- the
        -- one a resolving ability froze, at CR 608.2b's re-check.
        (Projection.framedWith (SourceContext.choicesOf acquisition source gs) source gs (Filter.contextIn gs perspective (Just source)))
          { -- Nothing HERE and filled below: this record is the context CR
            -- 202.3's computed bound is evaluated in. Not circular, since no
            -- Quantity arm reads this field.
            Filter.slotAmount = const Nothing,
            -- False HERE and laid over below, for slotAmount's reason.
            Filter.boundUnannounced = False,
            -- CR 508.5, asked of the SOURCE, the object CR 113.7 says the
            -- ability came from. A source that never attacked (Yare, a spell)
            -- has no creature to resolve it by, so CR 802.2a's controller
            -- chooses one defending player: any of them while the targets are
            -- being chosen (selectionLegal admits one player's alone), and at
            -- CR 608.2b the one the announcement chose (stampDefendingPlayers).
            Filter.defendingPlayers = case Defender.defendingPlayerOf Projection.viewWithLastKnownAnywhere source gs of
              Just defending -> [defending]
              Nothing -> maybe (Defender.designatedPlayers gs) Set.toList (Map.lookup Binding.chosenDefendingPlayers (Binding.slotPlayers bindings)),
            -- Nothing: a target slot is judged before the effect names anyone.
            Filter.recipient = Nothing,
            -- EMPTY: CR 702.122d's and 702.196b's prohibitions are read where
            -- the keyword's cost picks its candidates
            -- (Parun.Engine.Cost.tapCandidates), and neither cost targets (CR
            -- 115.10a).
            Filter.cantPayKeywordCost = Map.empty,
            -- Empty: Parun.Engine.Attach.hostsFor's to fill (CR 205.2a), and an
            -- announcement has no attach subject.
            Filter.subjectHostCardTypes = Set.empty,
            -- CR 603.2's NUMBERS out of the same environment, which the bound
            -- below reads through Quantity.InSlot. No Filter arm reads this
            -- map: it is Parun.Engine.Quantity's channel, CR 603.3d choosing
            -- the target before the ability object holds a binding of its own.
            Filter.boundAmounts = Map.mapMaybe Binding.Type.amount bindings,
            Filter.slotStickers = Map.mapMaybe Binding.Type.sticker bindings,
            Filter.slotVotes = Map.mapMaybe Binding.Type.votes bindings,
            -- Nothing: a target slot's filter sits in no Quantity.
            Filter.evaluated = Nothing,
            -- Nothing: rule 702.16k's targeting clause is read where the
            -- protection quality is (targetable below), and no atom here wants
            -- the aimer.
            Filter.aimingController = Nothing,
            -- Empty: CR 123.6's carrier stickers are read off a PROTECTION
            -- quality only; Parun.FilterPositionLintSpec's position lint keeps
            -- one out of a card's slot.
            Filter.carrierStickers = Seq.empty,
            -- CR 607.2a's last exiled card is the MANA unit's, never a slot's.
            Filter.sourceLastExiled = Nothing,
            -- CR 607.5: the ability announcing the slot, so an acquired one's
            -- "target card exiled with this" reads its own pair's exiles
            -- (myr-welder-acquired-dino-dna-copies-only-what-its-pair-exiled).
            Filter.reader = reader,
            -- CR 106.7, at both of CR 115's moments (Break the Ice).
            Filter.couldProduce = Production.couldProduce gs
          }
      -- Last known information for every object the bound refers to, targeted
      -- or not: the bound is part of this legality check, which reads a
      -- departed sibling's characteristics the same way (above)
      -- (counted-verdict-counts-a-dead-gauge-from-last-known-information).
      boundView = Projection.viewWithLastKnownAnywhere gs
      evaluated = amount >>= Quantity.evaluate boundView base gs source
      -- CR 109.4: the bound read for a candidate its controller controls,
      -- PlayerRef.Candidate standing for that player (Drown in the Loch); the
      -- shared number above for an amount that never names the candidate.
      evaluatedFor controller = case (amount, controller) of
        (Just quantity, Just pid) ->
          let named = Quantity.forCandidate pid quantity
           in if named /= quantity then Quantity.evaluate boundView base gs source named else evaluated
        _ -> evaluated
   in -- CR 202.3 / 601.2c: the slot's own computed bound. Read again at CR
      -- 608.2b rather than frozen at CR 601.2c.
      --
      -- Evaluated against the SOURCE, never against the candidate: the bound is
      -- one number for the whole slot, or one per controller (`evaluatedFor`).
      -- A Quantity.InSlot bound belongs to the announcement and not the source
      -- (CR 113.7, 603.2), so `boundAmounts` above carries it.
      --
      -- A THUNK: a slot whose filter never asks pays for no evaluation.
      base
        { Filter.slotAmount = evaluatedFor,
          -- CR 601.2b: the slot NAMES a bound and the announcement that would
          -- fix it has not been made. Only then, so a bound the announcement
          -- DID make and that still cannot be read stays vacuously False.
          -- Filter.boundUnannounced carries the rest of the argument.
          Filter.boundUnannounced = unannounced && Maybe.isJust amount && Maybe.isNothing (evaluatedFor perspective),
          -- The same floor for a filter reading X itself (Operand.AmountInSlot)
          -- rather than through the slot's amount.
          Filter.xUnannounced = unannounced && Maybe.isNothing (Binding.amountOf Binding.variableX bindings)
        }

-- CR 608.2h asked of a target SLOT: would it admit `host` as that object MOST
-- RECENTLY existed? An enumeration over a pool offers only what a zone holds
-- now, so a departed object is asked about by id. For CR 701.3a's search-side
-- question (Auratouched Mage killed in response to its own trigger). False when
-- nothing was filed.
lastKnownAdmits :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> ObjectId.ObjectId -> GameState.GameState -> Bool
lastKnownAdmits perspective source slot host gs =
  let context = slotContext Nothing perspective False Map.empty (Game.acquisitionOf source gs) source (TargetSlot.amount slot) gs
      admits view =
        poolHeldLastKnown (TargetSlot.pool slot) view
          && Maybe.maybe True (Filter.matches context view) (TargetSlot.filter slot)
   in -- lastKnownOf first, so a host still on the board falls to False rather than
      -- being answered off the live view: that board is attachmentFor's
      -- question.
      Maybe.isJust (Game.lastKnownOf host gs)
        && Maybe.maybe False admits (Projection.viewWithLastKnownAnywhere gs host)

-- Which pools could have held an object that no longer exists, judged from its
-- last known card types (CR 110.4). Not optional: an enchant ability keeps its
-- "creature" in the POOL, so matching only the filter would let a departed LAND
-- be enchanted by "enchant creature". No wildcard: a new Pool must answer here.
--
-- Answering False for every pool is caught (data/scenarios/aura's "CR 608.2h
-- whole card: an Auratouched Mage killed in response still finds the Aura and
-- reveals it to hand"); answering True reddens nothing. The other pools answer
-- False, the id naming nothing in another zone (CR 400.7).
poolHeldLastKnown :: Pool.Pool -> Filter.View -> Bool
poolHeldLastKnown pool view =
  let types = Filter.cardTypes view
      hasType t = Set.member t types
   in case pool of
        Pool.Creatures -> hasType CardType.Creature
        Pool.Permanents -> Foldable.any Card.isPermanentType (Set.toList types)
        Pool.AnyTarget -> hasType CardType.Creature || hasType CardType.Planeswalker || hasType CardType.Battle
        Pool.SpellsAndPermanents -> Foldable.any Card.isPermanentType (Set.toList types)
        -- Only the planeswalker half can be asked: the player half is looked up
        -- by PlayerId, as Pool.Players below is. Unproven: the one caller asks
        -- about an ENCHANT slot, and CR 702.5d rules this pair out.
        Pool.PlayersAndPlaneswalkers -> hasType CardType.Planeswalker
        -- The permanent half; for an exiled partner, CR 400.7's answer below.
        Pool.PermanentsAnd _ -> Foldable.any Card.isPermanentType (Set.toList types)
        Pool.Players -> False
        Pool.Spells -> False
        Pool.Abilities -> False
        Pool.SpellsAndAbilities -> False
        Pool.CardsInGraveyard _ -> False
        Pool.CardsInExile -> False
        Pool.CardsInAnte -> False
        Pool.CardsInHand -> False
        -- The battlefield half; neither card half is a permanent.
        Pool.CardsInGraveyardAnd partner _ -> case partner of
          GraveyardPartner.BattlefieldCreatures -> hasType CardType.Creature
          GraveyardPartner.ExiledCards -> False
          GraveyardPartner.SpellsAndPermanents -> Foldable.any Card.isPermanentType (Set.toList types)

-- CR 702.18a (shroud), CR 702.11b/702.11d (hexproof) and CR 702.16b
-- (protection): THE targeting-restriction gate, asked of a candidate the slot
-- has already admitted (CR 101.2).
--
-- `perspective` is who is AIMING: hexproof compares it with the CANDIDATE's
-- controller (opponentOf); shroud and protection name no player and stop the
-- candidate's own controller too. `sourceView` is WHAT is aiming, matched
-- against a quality with the CANDIDATE's controller as "you" (CR 109.5), and
-- `kind` answers "from activated and triggered abilities".
--
-- MEMBERSHIP OF EACH KEY, never the per-keyword count (CR 702.18b, 702.11h,
-- 702.16m): the quality rides the constructor, so a single-key lookup gets rule
-- 702.11f's card wrong. The POST-layer keywords, so a Humility'd Slippery Bogle
-- is targetable.
--
-- The battlefield conjunct is CR 113.6 and load-bearing: Pool.Spells tags a
-- stack object ToObject, whose projection still carries the card's printed
-- shroud.
--
-- The player halves ride the CR 613.10/613.11 player axis instead
-- (PlayerEffect.protectedFromTargeting, protectedFromGiven). `rowsOf` is the
-- caller's per-player gather, so the walk is taken once per player:
-- PlayerEffect.applying forces a whole-board gather whenever any permanent
-- carries a player ability.
--
-- EXHAUSTIVE over Recipient, so a new constructor breaks this build rather than
-- default to targetable.
targetable :: StackObjectKind.StackObjectKind -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> (PlayerId.PlayerId -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]) -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.View -> GameState.GameState -> Recipient.Recipient -> Bool
targetable kind pcs rowsOf perspective source sourceView gs recipient =
  let -- CR 702.11e / 702.18a: the AIMING player's exemptions (Detection Tower,
      -- Autumn Willow), forced only behind an ability that would stop them.
      exemptions = foldMap (PlayerEffect.hexproofExemptions . rowsOf) perspective
      restrictedObject oid =
        let keywords = Projection.keywordsGiven pcs oid gs
            -- The candidate's controller, read at most once and only where a
            -- hexproof or protection ability is present to ask about it. See
            -- opponentOf.
            controller = Projection.controllerOf oid gs
            hexproofs = Maybe.mapMaybe hexproofQuality (Map.keys keywords)
            -- CR 702.11b's Nothing stops every spell an opponent controls; CR
            -- 702.11d's Just stops only the ones whose source has the quality.
            -- CR 702.11f: any one of several stops it.
            --
            -- "Hexproof from activated and triggered abilities" (Volatile
            -- Stormdrake) names the aiming object and not its source, so
            -- IsAbility answers from `kind` here. `protects` below keeps the
            -- source's own answer (CR 702.16b).
            stops quality = case quality of
              Nothing -> True
              Just f -> Filter.matches (Filter.contextIn gs controller (Just source)) sourceView {Filter.ability = kind /= StackObjectKind.Spell} f
            -- CR 702.16b's qualities, read off the same keys. No opponentOf:
            -- protection from black stops its own controller's black spell.
            -- Otherwise `stops (Just f)` but for IsAbility.
            --
            -- CR 123.6's carrier stickers are the CANDIDATE's, which holds the
            -- protection ability, and not `source`'s.
            --
            -- CR 702.16k names the controller of the SPELL OR ABILITY as well
            -- as the source object's, so `perspective` (CR 113.8) goes in
            -- beside the quality (data/scenarios/target's "CR 702.16k / 702.16b
            -- a Saltfield Recluse the chosen player steals in response no
            -- longer weakens the Nemesis").
            protects =
              Filter.matches
                (Filter.contextIn gs controller (Just source))
                  { Filter.carrierStickers = Game.stickersOn oid gs,
                    Filter.aimingController = Just perspective
                  }
                sourceView
            -- The conjuncts are in cost order, which is why `sourceView` costs
            -- nothing on an ordinary board: only the last conjunct of each
            -- forces it.
            pastFor waived = Foldable.any (\you -> PlayerEffect.targetsPastOf waived exemptions you oid gs) perspective
            restricted =
              (Map.member Keyword.Shroud keywords && not (pastFor Untargetable.Shroud))
                || ( not (Foldable.null hexproofs)
                       && opponentOf (Game.teams gs) perspective controller
                       && Foldable.any stops hexproofs
                       && not (pastFor Untargetable.Hexproof)
                   )
                || Foldable.any protects (Maybe.mapMaybe Filter.protectionQuality (Map.keys keywords))
         in not (Set.member oid (GameState.battlefield gs) && restricted)
   in case recipient of
        -- CR 702.18a's and CR 702.11c's player halves, then CR 702.16b's. Two
        -- readers because shroud and hexproof narrow by WHO controls the spell
        -- and protection by the SOURCE; `perspective` goes along to the second
        -- for CR 702.16k's targeting clause (Filter.aimingController).
        Recipient.ToPlayer pid ->
          let rows = rowsOf pid
           in not (PlayerEffect.protectedFromTargeting rows (PlayerEffect.ignoresPlayerHexproof exemptions) kind perspective source sourceView pid gs)
                && not (PlayerEffect.protectedFromGiven rows (Just perspective) sourceView gs)
        Recipient.ToCreature oid -> restrictedObject oid
        Recipient.ToPlaneswalker oid -> restrictedObject oid
        Recipient.ToBattle oid -> restrictedObject oid
        Recipient.ToObject oid -> restrictedObject oid
        -- Unreachable: no pool holds a pile. Unrestricted, which is the answer
        -- rule 702 gives every candidate that is not a permanent.
        Recipient.ToPile _ -> True
        -- Rule 702 restricts targeting permanents and players alone, and the
        -- player who has a designation is not it.
        Recipient.ToTracker _ -> True

-- CR 700.13: does targeting this recipient make it a crime for this player?
wouldBeCrime :: PlayerId.PlayerId -> Recipient.Recipient -> GameState.GameState -> Bool
wouldBeCrime criminal recipient gs =
  let wronged = case (Recipient.playerOf recipient, Recipient.objectOf recipient) of
        (Just pid, _) -> Just pid
        (Nothing, Just oid) -> case Game.zoneOf oid gs of
          Just Zone.Battlefield -> Projection.controllerOf oid gs
          Just Zone.Stack -> Projection.controllerOf oid gs
          Just Zone.Graveyard -> fmap Object.owner (Game.lookupObject oid gs)
          _ -> Nothing
        (Nothing, Nothing) -> Nothing
   in Foldable.any (PlayerRelation.holds (Game.teams gs) PlayerRelation.Opponent criminal) wronged

-- CR 702.11b / CR 702.11d's "your opponents": is `perspective` (CR 109.5's
-- "you" for the spell or ability being aimed) an opponent (CR 102.3) of the
-- candidate's controller? False with no "you" or no controller.
--
-- Takes the controller rather than reading it, since targetable needs the same
-- answer and each read rebuilds the control-grant list.
opponentOf :: Teams.Teams -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Bool
opponentOf teams perspective controller = case (perspective, controller) of
  (Just you, Just c) -> Teams.areOpponents teams you c
  _ -> False

-- CR 702.11b / CR 702.11d: Nothing for a keyword that is not a hexproof
-- ability, `Just Nothing` for the unqualified one, and `Just (Just q)` for
-- "hexproof from q".
hexproofQuality :: Keyword.Keyword -> Maybe (Maybe (Filter.Type.Filter Keyword.Keyword))
hexproofQuality keyword = case keyword of
  Keyword.Hexproof quality -> Just quality
  _ -> Nothing

-- CR 702.11d / 702.16b: the source qualities the battlefield's hexproof and
-- protection abilities name, as one filter: the empty Or where there are none.
aimedQualities :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Filter.Type.Filter Keyword.Keyword
aimedQualities pcs gs =
  let qualitiesOf keyword = Maybe.maybeToList (Monad.join (hexproofQuality keyword)) <> Maybe.maybeToList (Filter.protectionQuality keyword)
   in Filter.Type.Or (Foldable.concatMap (Foldable.concatMap qualitiesOf . Map.keys . (\oid -> Projection.keywordsGiven pcs oid gs)) (Set.toAscList (GameState.battlefield gs)))

-- Every base pool that is a function of the GAME STATE alone, taken once and
-- shared by every slot of every ability in one enumeration. A graveyard pool
-- cannot be here: see basePoolGiven.
--
-- LAZY FIELDS: an enumeration whose abilities all target creatures pays for the
-- creature walk and nothing else.
--
-- NOT a Map keyed by Pool, so that a new Pool constructor breaks the build at
-- basePoolGiven's case rather than slipping through a lookup.
data Pools = MkPools
  { -- The board the pools were taken from, which every question over them
    -- reads its projections and controllers off.
    board :: Snapshot.Snapshot,
    creaturePool :: Set.Set Recipient.Recipient,
    playerPool :: Set.Set Recipient.Recipient,
    anyTargetPool :: Set.Set Recipient.Recipient,
    permanentPool :: Set.Set Recipient.Recipient,
    spellPool :: Set.Set Recipient.Recipient,
    abilityPool :: Set.Set Recipient.Recipient,
    spellsAndPermanentsPool :: Set.Set Recipient.Recipient,
    playersAndPlaneswalkersPool :: Set.Set Recipient.Recipient,
    exilePool :: Set.Set Recipient.Recipient,
    antePool :: Set.Set Recipient.Recipient,
    commanderPool :: Set.Set Recipient.Recipient,
    trackerPool :: Set.Set Recipient.Recipient,
    -- Not a pool of recipients: the CR 101.2 targeting prohibitions in force,
    -- beside the CR 601.2c requirements TargetRestriction.stops passes over.
    -- Lazy, so a slot that asks none gathers nothing.
    targetRestrictionRows :: [TargetRestriction.Row],
    -- The players an effect keeps from committing crimes (CR 700.13), none
    -- where CR 608.2b judges a target already chosen: a crime is committed as
    -- one is chosen. Lazy likewise.
    crimeless :: Set.Set PlayerId.PlayerId
  }

poolsOf :: Snapshot.Snapshot -> Pools
poolsOf b@(Snapshot.MkSnapshot {Snapshot.state = gs}) =
  let pcs = Snapshot.projected b
   in MkPools
        { board = b,
          creaturePool = creatureRecipientsGiven pcs gs,
          playerPool = playerRecipients gs,
          anyTargetPool =
            Set.union
              (playerRecipients gs)
              ( onePerObject
                  [ creatureRecipientsGiven pcs gs,
                    planeswalkerRecipientsGiven pcs gs,
                    battleRecipientsGiven pcs gs
                  ]
              ),
          permanentPool = permanentRecipients gs,
          spellPool = spellRecipients gs,
          abilityPool = abilityRecipients gs,
          spellsAndPermanentsPool = Set.union (spellRecipients gs) (permanentRecipients gs),
          -- No onePerObject: a player and an object share no candidate.
          playersAndPlaneswalkersPool =
            Set.union (playerRecipients gs) (planeswalkerRecipientsGiven pcs gs),
          exilePool = exileRecipients gs,
          antePool = anteRecipients gs,
          commanderPool = commanderRecipients gs,
          trackerPool = trackerRecipients gs,
          targetRestrictionRows = TargetRestriction.rows gs,
          crimeless = Set.fromList (filter (\pid -> PlayerEffect.prohibitsCrimes pid gs) (Game.stillPlaying gs))
        }

-- wholePools for a CR 608.2b re-check.
resolvingPools :: GameState.GameState -> Pools
resolvingPools gs = (wholePools gs) {crimeless = Set.empty}

wholePools :: GameState.GameState -> Pools
wholePools gs = poolsOf (Snapshot.whole gs)

-- The pool's base recipient set, each candidate tagged with how it is
-- referenced (CR 115).
--
-- The Context is the SAME one the Filter is matched against. Only an arm naming
-- a GRAVEYARD reads it and `bindings`: CR 400.1's per-player zones make it say
-- whose, so it is built here per slot where every shared zone's is hoisted into
-- Pools.
basePoolGiven :: Pools -> Filter.Context -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Pool.Pool -> Set.Set Recipient.Recipient
basePoolGiven pools context bindings pool =
  let gs = Snapshot.state (board pools)
      partnerPool partner = case partner of
        GraveyardPartner.BattlefieldCreatures -> creaturePool pools
        GraveyardPartner.ExiledCards -> exilePool pools
        GraveyardPartner.SpellsAndPermanents -> spellsAndPermanentsPool pools
   in case pool of
        Pool.Creatures -> creaturePool pools
        Pool.Players -> playerPool pools
        Pool.AnyTarget -> anyTargetPool pools
        Pool.Permanents -> permanentPool pools
        Pool.Spells -> spellPool pools
        Pool.Abilities -> abilityPool pools
        Pool.SpellsAndPermanents -> spellsAndPermanentsPool pools
        -- Disjoint halves (CR 113.9).
        Pool.SpellsAndAbilities -> Set.union (spellPool pools) (abilityPool pools)
        Pool.PlayersAndPlaneswalkers -> playersAndPlaneswalkersPool pools
        -- Disjoint halves: a player, or a card in another zone.
        Pool.PermanentsAnd partner -> Set.union (permanentPool pools) $ case partner of
          PermanentPartner.Players -> playerPool pools
          PermanentPartner.ExiledCards -> exilePool pools
          PermanentPartner.Commanders -> commanderPool pools
          PermanentPartner.Trackers -> trackerPool pools
        Pool.CardsInGraveyard scope -> graveyardRecipients context bindings scope gs
        -- CR 406.1's whole zone, face-down cards included. CR 406.4's
        -- per-chooser narrowing is NOT taken here: a face-down card a player
        -- may not look at is still a LEGAL target, through the pile they
        -- choose, so dropping it would make CR 608.2b fizzle that target.
        -- `piledOffer` narrows where the prompt is raised.
        Pool.CardsInExile -> exilePool pools
        Pool.CardsInAnte -> antePool pools
        -- Whose depends on who is aiming, so it is no thunk of Pools.
        Pool.CardsInHand -> foldMap (\pid -> Set.fromList (fmap Recipient.ToObject (Game.cardsIn Zone.Hand pid gs))) (Filter.perspective context)
        -- Built HERE rather than hoisted into Pools: the graveyard half is
        -- per-slot. The partner is the shared thunk.
        Pool.CardsInGraveyardAnd partner scope ->
          Set.union (partnerPool partner) (graveyardRecipients context bindings scope gs)

-- CR 115.2 with CR 109.2: creatures on the battlefield, tagged ToCreature.
-- Reads Projection.isCreatureGiven, so a permanent made a creature by the layer
-- system counts and one that lost the type does not.
creatureRecipientsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Set.Set Recipient.Recipient
creatureRecipientsGiven pcs gs =
  let isCreatureId oid = Projection.isCreatureGiven pcs oid gs
   in Set.fromList
        . fmap Recipient.ToCreature
        $ Foldable.concatMap
          (filter isCreatureId . (\pid -> Game.zoneMembers Zone.Battlefield pid gs))
          (Game.stillPlaying gs)

-- CR 115.4 and CR 115.2: planeswalkers on the battlefield, tagged
-- ToPlaneswalker. The tag doesn't settle which of CR 120.3's results damage has
-- (Projection.damagedCardTypes does), so a permanent with both card types is
-- deduplicated by onePerObject.
planeswalkerRecipientsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Set.Set Recipient.Recipient
planeswalkerRecipientsGiven pcs gs =
  let isPlaneswalkerId oid = Projection.isPlaneswalkerGiven pcs oid gs
   in Set.fromList
        . fmap Recipient.ToPlaneswalker
        $ Foldable.concatMap
          (filter isPlaneswalkerId . (\pid -> Game.zoneMembers Zone.Battlefield pid gs))
          (Game.stillPlaying gs)

-- CR 115.4: battles on the battlefield, tagged ToBattle, whoever controls or
-- protects them: being a legal target is not being attackable (CR 310.9b).
battleRecipientsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Set.Set Recipient.Recipient
battleRecipientsGiven pcs gs =
  let isBattleId oid = Projection.isBattleGiven pcs oid gs
   in Set.fromList
        . fmap Recipient.ToBattle
        $ Foldable.concatMap
          (filter isBattleId . (\pid -> Game.zoneMembers Zone.Battlefield pid gs))
          (Game.stillPlaying gs)

-- CR 115.4: a PERMANENT with more than one of the listed card types is one
-- candidate and not one per type.
--
-- The survivor keeps the earliest list's tag, which carries no rules weight:
-- Projection.damagedCardTypes reads the projected card types as the damage is
-- applied. It can differ from the tag a target was chosen under, so CR 608.2b's
-- re-validation (stillLegalAmong) asks after the object.
onePerObject :: [Set.Set Recipient.Recipient] -> Set.Set Recipient.Recipient
onePerObject sets =
  let step (seen, kept) recipient = case Recipient.objectOf recipient of
        Nothing -> (seen, recipient : kept)
        Just oid ->
          if Set.member oid seen
            then (seen, kept)
            else (Set.insert oid seen, recipient : kept)
   in Set.fromList (snd (Foldable.foldl' step (Set.empty, []) (Foldable.concatMap Set.toList sets)))

-- CR 115: players still in the game, tagged ToPlayer.
playerRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
playerRecipients gs = Set.fromList (fmap Recipient.ToPlayer (Game.stillPlaying gs))

-- CR 110.1: permanents on the battlefield, tagged ToObject.
permanentRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
permanentRecipients gs = Set.fromList (fmap Recipient.ToObject (Set.toList (GameState.battlefield gs)))

-- CR 112.1 / 112.1a: only spells on the stack, tagged ToObject.
spellRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
spellRecipients gs = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Game.isSpell oid gs) (TurnRegisters.stack (GameState.turn gs))))

-- CR 113.9: the activated and triggered abilities on the stack, tagged
-- ToObject. A MANA ability needs no filtering out (CR 605.3b, 605.4a).
abilityRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
abilityRecipients gs = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Game.isAbility oid gs) (TurnRegisters.stack (GameState.turn gs))))

-- CR 404.1: the cards in the graveyards the scope names, tagged ToObject.
-- Per-OWNER (CR 400.3): CR 108.4 gives a card in a graveyard no controller.
--
-- Whose graveyard is the ZoneScope's answer, read by zoneScopePlayers:
--
-- - Scoped is PlayerEffect.playersInScope's; Nothing, an absent perspective, is
--   no players.
--
-- - InSlot is the PLAYER recipients another slot of the same announcement holds
--   (Dwell on the Past's "their graveyard"). At CR 601.2c nothing is chosen
--   yet, so legalSets passes the named slot's own LEGAL SET, and the union is a
--   superset of any one coherent answer: slotCapacities narrows the count and
--   selectionLegal judges the whole. At CR 608.2b the slots are FILLED and it
--   is the one player named. A slot holding an object contributes nothing. A
--   slot itself InSlot-scoped is empty here rather than recurring.
--
-- - ControllerOfBound is the controller of the OBJECT the slot holds, by last
--   known information once it has moved (CR 608.2h), and folded over the whole
--   set as InSlot is. With a blocker slot it reads the controller as of the
--   last block (Count.controllerWhenLastBlockedBy).
graveyardRecipients :: Filter.Context -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ZoneScope.ZoneScope -> GameState.GameState -> Set.Set Recipient.Recipient
graveyardRecipients context bindings scope gs =
  graveyardsOf (zoneScopePlayers (Count.reachOf context gs) (Filter.perspective context) bindings scope gs) gs

-- The players a ZoneScope names, for a target pool and for
-- ObjectRef.EachCardInGraveyard's sweep (CR 608.2c).
--
-- Every arm is cut to `reach`'s Players.table (CR 801.4 for a target pool, CR
-- 801.10 at resolution); Scoped's playersInScope has already cut. `reach` is
-- the perspective but for a planar source, which cuts nobody (CR 801.18,
-- Plane.rangePerspective). In APNAP order (CR 608.2f, CR 101.4), the order a
-- sweep asks for.
zoneScopePlayers :: Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ZoneScope.ZoneScope -> GameState.GameState -> [PlayerId.PlayerId]
zoneScopePlayers reach perspective bindings scope gs =
  let reached = Players.table reach gs
      named = case scope of
        ZoneScope.Scoped playerScope -> Maybe.fromMaybe [] (PlayerEffect.playersInScope Nothing reach perspective gs playerScope)
        ZoneScope.InSlot slot ->
          filter (\x -> Foldable.elem x reached) (Maybe.mapMaybe Recipient.playerOf (Set.toList (Map.findWithDefault Set.empty slot bindings)))
        ZoneScope.ControllerOfBound slot Nothing ->
          filter (\x -> Foldable.elem x reached) $
            Maybe.mapMaybe
              (\oid -> Projection.controllerWithLastKnown oid gs)
              (objectsIn slot)
        ZoneScope.ControllerOfBound slot (Just blocker) ->
          filter (\x -> Foldable.elem x reached) $ do
            oid <- objectsIn slot
            wall <- objectsIn blocker
            Maybe.maybeToList (Count.controllerWhenLastBlockedBy oid wall gs)
        ZoneScope.BoundPlayer pid -> filter (\x -> Foldable.elem x reached) [pid]
      objectsIn slot = Maybe.mapMaybe Recipient.objectOf (Set.toList (Map.findWithDefault Set.empty slot bindings))
   in filter (\x -> Foldable.elem x named) (Game.apnapOrder gs)

graveyardsOf :: [PlayerId.PlayerId] -> GameState.GameState -> Set.Set Recipient.Recipient
graveyardsOf pids gs =
  Set.fromList
    . fmap Recipient.ToObject
    $ Foldable.concatMap (\pid -> Game.cardsIn Zone.Graveyard pid gs) pids

-- CR 406.1: the cards in the exile zone, tagged ToObject. No scope, the zone
-- being shared by all players (CR 400.1), and no stillPlaying filter: CR
-- 800.4a's sweep (Departure.objectsLeaveWith) has already deleted a departing
-- player's cards from it.
--
-- EVERY exiled card, face up or face down: CR 406.4's substitution is per
-- chooser, so it is `piledOffer`'s. Taking it here would answer for whoever the
-- enumeration's first slot belonged to.
exileRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
exileRecipients gs = Set.fromList (fmap Recipient.ToObject (Game.cardsInExile gs))

-- CR 407: the cards in the ante zone, tagged ToObject. A shared zone (CR
-- 400.1), and public (CR 400.2), so no CR 406.4 pile narrows it.
anteRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
anteRecipients gs = Set.fromList (fmap Recipient.ToObject (Set.toList (GameState.ante gs)))

-- CR 408.1 / 903.3: the commanders in the command zone, tagged ToObject,
-- whoever owns each.
commanderRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
commanderRecipients gs = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Commander.isCommander oid gs) (Set.toList (GameState.command gs))))

-- CR 114.1 / 309.2b / 408.1: the command zone's objects, tagged ToObject, and
-- the designations in play, tagged ToTracker.
trackerRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
trackerRecipients gs = Set.fromList (fmap Recipient.ToObject (Set.toList (GameState.command gs)) <> fmap Recipient.ToTracker (trackersInPlay gs))

-- The designations that are gameplay trackers, each while something has it:
-- docs/decisions/which-designations-are-gameplay-trackers.md.
trackersInPlay :: GameState.GameState -> [Tracker.Tracker]
trackersInPlay gs =
  let held = filter (\designation -> Maybe.isJust (Turn.holderOf designation gs)) [SoleDesignation.Crown Crown.Monarch, SoleDesignation.Initiative]
      blessed pid = Foldable.any (Set.member PlayerDesignation.CitysBlessing . Player.designations) (Map.lookup pid (GameState.players gs))
   in fmap Tracker.Sole held
        <> fmap Tracker.CitysBlessing (filter blessed (Game.stillPlaying gs))
        <> (Tracker.DayAndNight <$ Monad.guard (Maybe.isJust (GameState.daytime gs)))

-- The player who has a tracker; Nothing for day and night, which the game has
-- (CR 732.1).
trackerHolder :: Tracker.Tracker -> GameState.GameState -> Maybe PlayerId.PlayerId
trackerHolder tracker gs = case tracker of
  Tracker.Sole designation -> Turn.holderOf designation gs
  Tracker.CitysBlessing pid -> Just pid
  Tracker.DayAndNight -> Nothing

-- CR 608.2b: a target that left the zone it was chosen in is illegal (CR
-- 400.7), and legality is otherwise re-judged against the slot in the current
-- state.
--
-- `bindings` is the resolving object's OWN chosen targets, so a
-- ZoneScope.InSlot pool reads the one player the spell named.
--
-- Judged by object, not tag: a permanent targeted as a planeswalker that is a
-- creature now is the same target (CR 115.4), and comes back under the tag it
-- has NOW:
--   cr-608-2b-any-target-stays-legal-when-a-planeswalker-becomes-a-creature
--   cr-608-2b-any-target-stays-legal-when-a-creature-becomes-a-planeswalker-again
stillLegalAlone :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient -> GameState.GameState -> Set.Set Recipient.Recipient
stillLegalAlone kind reader requirements perspective bindings acquisition source slot recipients gs =
  let named = Set.map Recipient.referent recipients
   in if Set.null named then Set.empty else Set.filter (\recipient -> Set.member (Recipient.referent recipient) named) (legalRecipientsGiven kind reader requirements (resolvingPools gs) perspective False bindings acquisition source slot)

-- CR 608.2b over one slot's targets: each judged alone (stillLegalAlone), then
-- the survivors together against the slot's `total`, which refuses them all
-- (Reunion of the House's ruling), and its `together` (togetherRefused;
-- V.A.T.S.'s ruling, 2024-03-08). Both are over the targets still legal alone
-- (docs/decisions/a-capped-target-set-is-re-totalled-over-its-legal-targets.md,
-- docs/decisions/whether-an-illegal-target-counts-among-targets-with-different-controllers.md),
-- as in the scenarios named for V.A.T.S. and Rivals' Duel and
-- cr-608-2b-the-super-hero-civil-war-leaves-a-hexproof-target-out-of-its-total.
stillLegalAmong :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient -> GameState.GameState -> Set.Set Recipient.Recipient
stillLegalAmong kind reader requirements perspective bindings acquisition source slot recipients gs =
  let alone = stillLegalAlone kind reader requirements perspective bindings acquisition source slot recipients gs
   in Set.difference alone (Set.union (togetherRefused acquisition source slot alone gs) (totalRefused (countingBy reader perspective bindings source gs) slot alone gs))

-- CR 303.4c: is `recipient` still one the slot ADMITS? stillLegalAlone's
-- question minus rule 702's targeting restrictions; see admittedRecipients.
--
-- Takes the Pools the CALLER has already built, so a state-based-action pass
-- gathers them once and not per Aura.
stillAdmitted :: Pools -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Recipient.Recipient -> TargetSlot.TargetSlot -> Bool
stillAdmitted pools perspective source recipient slot =
  Set.member recipient (admittedGiven Nothing pools perspective False Map.empty (Game.acquisitionOf source (Snapshot.state (board pools))) source slot)

-- CR 601.2c's announcements a payability gate still has to consider, as the
-- slot maps each would bind: every subset of each slot's WHOLE legal set
-- (legalSets) whose size `ranges` (aimingRanges) admits. A gate asked before
-- the announcement is an EXISTENCE question over these (CR 601.2). An "up to"
-- slot binds none as one of its answers (Parun.CostSpec's "Urgent Necropsy"
-- group), and an empty subset is omitted from the map.
--
-- Only up to interchangeable targets: `referent` names what a slot's member IS
-- (a creature and the same object as a permanent are one target), and two
-- referents with one `signature` and the same slots they are legal for are told
-- apart by nothing the caller reads (Parun.Engine.Cost.aimingSignature). So one
-- aiming per way of drawing COUNTS from each class stands for all of them.
--
-- Per class, each slot draws some number of its members, and the slots may
-- share members (CR 115.3), so the distinct members a class contributes range
-- from the largest draw to the smaller of the draws' sum and the class's size.
-- Every such number is realised by dealing the first that-many members to the
-- slots round the class in turn.
--
-- Polynomial in the slots' legal sets for a fixed number of classes, where
-- every subset is exponential (Parun.CostSpec's "Clever Concealment" group).
aimingsBy :: (Ord a, Ord r, Ord k) => (a -> r) -> (r -> k) -> Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map SlotName.SlotName (Set.Set a) -> [Map.Map SlotName.SlotName (Set.Set a)]
aimingsBy referent signature ranges slots =
  let forms =
        Map.fromListWith
          Map.union
          ( do
              (name, members) <- Map.toList slots
              a <- Set.toList members
              pure (referent a, Map.singleton name a)
          )
      classes = zip [0 :: Int ..] (Map.elems (Map.fromListWith (flip (<>)) (fmap (\(r, fs) -> ((signature r, Map.keysSet fs), [r])) (Map.toList forms))))
      legalIn name i = case Map.lookup i (Map.fromList classes) of
        Just (r : _) -> maybe False (Map.member name) (Map.lookup r forms)
        _ -> False
      -- One slot's draws: how many members of each class it may hold, at every
      -- count its range admits.
      draws name =
        let (lo, hi) = Map.findWithDefault (1, 1) name ranges
            open = fmap (Bifunctor.second Foldable.length) (filter (\(i, _) -> legalIn name i) classes)
            split k avail = case avail of
              [] -> Monad.guard (k == 0) *> [Map.empty]
              (i, n) : rest -> do
                j <- [0 .. min k n]
                m <- split (k - j) rest
                pure (if j == 0 then m else Map.insert i j m)
         in Foldable.concatMap (\x -> split x open) [Natural.toIntSaturating lo .. Natural.toIntSaturating hi]
      realise drawn =
        let demands i = do
              (name, m) <- drawn
              Just j <- [Map.lookup i m]
              pure (name, j)
            unions = do
              (i, members) <- classes
              let ds = demands i
              Monad.guard (not (Foldable.null ds))
              pure (fmap ((,) i) [Foldable.maximum (fmap snd ds) .. min (Foldable.sum (fmap snd ds)) (Foldable.length members)])
         in fmap (build drawn . Map.fromList) (sequenceA unions)
      build drawn sizes =
        let dealt (i, members) =
              case Map.lookup i sizes of
                Nothing -> []
                Just u ->
                  let chosen = take u members
                      go at drawing = case drawing of
                        [] -> []
                        (name, j) : rest -> fmap ((,) name) (foldMap (take j . drop (mod at u) . NonEmpty.toList . NonEmpty.cycle) (NonEmpty.nonEmpty chosen)) <> go (at + j) rest
                   in go
                        0
                        ( do
                            (name, m) <- drawn
                            Just j <- [Map.lookup i m]
                            pure (name, j)
                        )
            place m (name, r) = maybe m (\a -> Map.insertWith Set.union name (Set.singleton a) m) (Map.lookup name =<< Map.lookup r forms)
         in Foldable.foldl' place Map.empty (Foldable.concatMap dealt classes)
   in Foldable.concatMap realise (traverse (\name -> fmap ((,) name) (draws name)) (Map.keys slots))

-- CR 601.2c: the legal sets once per answer the slots a POOL names could take,
-- and which slots those are. Each answer narrows the slot it names to itself
-- and the slots whose pool reads it to what it reaches, so a walk over one
-- narrowed map needs no joint check for the pool's sake.
--
-- Only a named slot taking at most one target, whose own pool names none, is
-- split, and only a dependent whose pool is its one read of a sibling is
-- narrowed: `legalUnder` is asked with the named slots alone bound, which would
-- misjudge a filter or bound reading another. `ranges` is aimingRanges over
-- `sets`. A map with nothing to split comes back whole.
poolSplits :: (Map.Map SlotName.SlotName Binding.Type.Binding -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> (Set.Set SlotName.SlotName, [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)])
poolSplits legalUnder ranges slots sets =
  let declared = Map.keysSet slots
      namedBy = scopeSlot . TargetSlot.pool
      splittable name =
        maybe False ((<= 1) . snd) (Map.lookup name ranges)
          && maybe False (not . dependsOnSlot . TargetSlot.pool) (Map.lookup name slots)
      split = Set.filter splittable (Set.fromList (Maybe.mapMaybe namedBy (Map.elems slots)))
      answers name =
        (Monad.guard (maybe False ((== 0) . fst) (Map.lookup name ranges)) *> [Set.empty])
          <> fmap Set.singleton (Set.toList (Map.findWithDefault Set.empty name sets))
      poolOnly = Set.null . siblingReads declared
      narrowed chosen =
        let bindings = fmap Binding.toRecipients (Map.filter (not . Set.null) chosen)
            narrow name legal = case Map.lookup name slots of
              Just slot | maybe False (\x -> Set.member x split) (namedBy slot), poolOnly slot -> Set.intersection legal (legalUnder bindings slot)
              _ -> legal
         in Map.union chosen (Map.mapWithKey narrow sets)
   in (split, fmap (narrowed . Map.fromList) (traverse (\name -> fmap ((,) name) (answers name)) (Set.toList split)))

-- CR 601.2c: these legal sets once per value a Sharing slot's targets could
-- have in common, the slot narrowed to that value's holders (or to one target
-- holding none), so every aiming walked shares it:
-- cr-601-2f-under-hinata-v-a-t-s-on-two-swamps-is-offered-with-a-toughness-shared--control
sharingSplits :: GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)]
sharingSplits gs slots sets =
  let groups name legal = case Map.lookup name slots >>= TargetSlot.together of
        Just (Together.Sharing axis)
          | Set.size legal > 1 ->
              let keyed r = case foldMap Set.toList (differingValues axis gs r) of
                    [] -> [(Left r, Set.singleton r)]
                    values -> fmap (\v -> (Right v, Set.singleton r)) values
               in Map.elems (Map.fromListWith Set.union (Foldable.concatMap keyed (Set.toList legal)))
        _ -> [legal]
   in Map.traverseWithKey groups sets

-- The siblings a slot's filter excludes (a printed "other", CR 601.2c), where
-- its top-level Not (IsBound _) conjuncts are its only reads of a sibling;
-- Nothing where it reads one any other way.
exclusions :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Maybe (Set.Set SlotName.SlotName)
exclusions declared slot =
  let conjuncts = case TargetSlot.filter slot of
        Nothing -> []
        Just (Filter.Type.And fs) -> fs
        Just f -> [f]
      excluded f = case f of
        Filter.Type.Not (Filter.Type.IsBound name) | Set.member name declared -> Just name
        _ -> Nothing
      (named, rest) = List.partition (Maybe.isJust . excluded) conjuncts
   in if Foldable.all (Set.disjoint declared . BoundSlots.boundSlots) rest then Just (Set.fromList (Maybe.mapMaybe excluded named)) else Nothing

-- CR 601.2c: the slots whose members the joint check tells apart one by one --
-- a slot whose pool names one poolSplits did not split (`split`), whose filter
-- reads a sibling other than by `exclusions`, or whose bound reads one in any
-- shape but membersGauge's, and every slot so read. jointSignature classes
-- every other slot's members.
apartSlots :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
apartSlots split slots =
  let declared = Map.keysSet slots
      unsplit = Set.difference declared split
      named slot = Set.intersection unsplit (foldMap Set.singleton (scopeSlot (TargetSlot.pool slot)))
      filterReads slot = Set.intersection declared (foldMap BoundSlots.boundSlots (TargetSlot.filter slot))
      gauge slot = fmap fst (membersGauge declared slots slot)
      apart name slot =
        let byPool = named slot
            byFilter = if Maybe.isJust (exclusions declared slot) then Set.empty else filterReads slot
            bound = boundSiblings declared slot
            byBound = if Maybe.isJust (gauge slot) then Set.empty else bound
            read_ = Set.unions [byPool, byFilter, byBound]
         in if Set.null read_ then Set.empty else Set.insert name read_
   in Map.foldMapWithKey apart slots

-- Must a walk over these slots stop at subsetBudget? Where an apart slot, or
-- an exclusion with a slot named between its two (jointSignature's
-- `crowded`), sits beside a slot taking several targets, that slot may hold
-- classes of one recipient, and the walk is every subset of them. So may a
-- Differing slot taking several that `matched` (matchedSlots) leaves out,
-- whose classes are as many as the values its candidates share.
cappedWalk :: Set.Set SlotName.SlotName -> Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Bool
cappedWalk apart matched ranges slots =
  let wide name = maybe False ((> 1) . snd) (Map.lookup name ranges)
      differing slot = case TargetSlot.together slot of
        Just (Together.Differing _) -> True
        _ -> False
   in ((not (Set.null apart) || not (Foldable.null (crowdedPairs (Map.keysSet slots) slots))) && Foldable.any wide (Map.keys slots))
        || Foldable.any wide (Set.toList (Set.difference (Map.keysSet (Map.filter differing slots)) matched))

-- CR 601.2c: the Differing slots taking several targets whose candidates no
-- sibling slot holds, which jointSignature classes without the values they
-- share and apartAiming settles once the walk has drawn its counts.
--
-- Unprinted: a Differing slot taking several targets beside a slot holding
-- some of its candidates, which is left to the capped walk (cappedWalk).
-- Parun.AbilitySlotLintSpec's "no card writes a joint check only the capped
-- walk prices" keeps it off every spell.
matchedSlots :: Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName
matchedSlots ranges slots sets =
  let referents name = Set.map aimedAt (Map.findWithDefault Set.empty name sets)
      wide name = maybe False ((> 1) . snd) (Map.lookup name ranges)
      differing slot = case TargetSlot.together slot of
        Just (Together.Differing _) -> True
        _ -> False
      alone name = Foldable.all (Set.disjoint (referents name) . referents) (filter (/= name) (Map.keys slots))
   in Set.filter (\name -> wide name && alone name) (Map.keysSet (Map.filter differing slots))

-- What a recipient IS: one object answering under two tags is one candidate.
aimedAt :: Recipient.Recipient -> Recipient.Recipient
aimedAt a = maybe a Recipient.ToObject (Recipient.objectOf a)

-- CR 601.2c: this aiming with each `matched` slot (matchedSlots) refilled from
-- its candidates by as many of each class (`classOf`, the walk's signature of a
-- referent) as the walk drew, no two sharing a value on its axis, or Nothing
-- where no such refill exists (pickApart). The walk classes a matched slot's
-- members without the values they share, so only its counts per class stand.
-- (Parun.CostSpec's "Behold the Sinister Six!" group)
apartAiming :: (Ord k) => GameState.GameState -> (Recipient.Recipient -> k) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
apartAiming gs classOf slots matched sets aiming =
  let refill aimed name = case Map.lookup name slots >>= TargetSlot.together of
        Just (Together.Differing axis) ->
          let drawn = Map.findWithDefault Set.empty name aimed
              demand = Map.fromListWith (+) (fmap (\a -> (classOf (aimedAt a), 1 :: Natural.Type.Natural)) (Set.toList drawn))
              candidates = Map.elems (Map.fromList (fmap (\a -> (aimedAt a, a)) (Set.toList (Map.findWithDefault Set.empty name sets))))
              valued = do
                a <- candidates
                Just values <- [differingValues axis gs a]
                pure (classOf (aimedAt a), values, a)
              refilled picked = if Foldable.null picked then Map.delete name aimed else Map.insert name (Set.fromList picked) aimed
           in if Set.null drawn then Just aimed else fmap refilled (pickApart demand valued)
        _ -> Just aimed
   in Foldable.foldlM refill aiming (Set.toList matched)

-- As many candidates of each class as `demand` asks, no two sharing a value,
-- or Nothing where there are not. Exact: a candidate holding no value another
-- holds collides with nothing, so it is taken first; a candidate holding one
-- shared value takes that value, so the rest is a matching of each class's
-- remaining demand to the values its candidates hold (matchAll); only the
-- candidates holding several shared values are searched subset by subset.
pickApart :: (Ord k, Ord v) => Map.Map k Natural.Type.Natural -> [(k, Set.Set v, a)] -> Maybe [a]
pickApart demand candidates =
  let asked k = Map.findWithDefault 0 k demand
      wanted = do
        c@(k, _, _) <- candidates
        Monad.guard (asked k > 0)
        pure c
      holders =
        Map.fromListWith
          (+)
          ( do
              (_, values, _) <- wanted
              v <- Set.toList values
              pure (v, 1 :: Natural.Type.Natural)
          )
      tagged = fmap (\(k, values, a) -> (k, Set.filter (\v -> Map.findWithDefault 0 v holders > 1) values, a)) wanted
      (several, rest) = List.partition (\(_, shared, _) -> Set.size shared > 1) tagged
      (free, single) = List.partition (\(_, shared, _) -> Set.null shared) rest
      packings used counts pending = case pending of
        [] -> [(used, counts, [])]
        (k, shared, a) : more ->
          fmap (\(used', counts', picked) -> (used', counts', a : picked)) (filter (\(_, _, _) -> Set.disjoint shared used && (Map.findWithDefault 0 k counts < asked k)) (packings (Set.union shared used) (Map.insertWith (+) k 1 counts) more))
            <> packings used counts more
      complete (used, counts, picked) =
        let residual k = asked k - Map.findWithDefault 0 k counts
            freeTaken k =
              List.genericTake
                (residual k)
                (fmap (\(_, _, a) -> a) (filter (\(k', _, _) -> k' == k) free))
            unmet k = residual k - Natural.length (freeTaken k)
            options =
              Map.fromListWith
                (\_ firstSeen -> firstSeen)
                ( do
                    (k, shared, a) <- single
                    v <- Set.toList shared
                    Monad.guard (not (Set.member v used))
                    pure ((k, v), a)
                )
            units = Map.fromList (zip [0 :: Int ..] (Foldable.concatMap (\k -> List.genericReplicate (unmet k) k) (Map.keys demand)))
            adjacency k = fmap snd (filter (\(k', _) -> k' == k) (Map.keys options))
            matchedTo matching = Maybe.mapMaybe (\(v, unit) -> Map.lookup unit units >>= \k -> Map.lookup (k, v) options) (Map.toList matching)
         in fmap (\matching -> picked <> Foldable.concatMap freeTaken (Map.keys demand) <> matchedTo matching) (matchAll (fmap adjacency (Map.elems units)))
   in Maybe.listToMaybe (Maybe.mapMaybe complete (packings Set.empty Map.empty several))

-- A value for every unit among those it may take, no value taken twice, as
-- value to unit index, or Nothing where there is none: Kuhn's augmenting
-- paths.
matchAll :: (Ord v) => [[v]] -> Maybe (Map.Map v Int)
matchAll units =
  let adjacency = Map.fromList (zip [0 :: Int ..] units)
      augment unit seen matching =
        let go options visited = case options of
              [] -> Left visited
              v : more
                | Set.member v visited -> go more visited
                | otherwise -> case Map.lookup v matching of
                    Nothing -> Right (Map.insert v unit matching)
                    Just holder -> case augment holder (Set.insert v visited) matching of
                      Right matching' -> Right (Map.insert v unit matching')
                      Left visited' -> go more visited'
         in go (Map.findWithDefault [] unit adjacency) seen
      place matching unit = either (const Nothing) Just (augment unit Set.empty matching)
   in Foldable.foldlM place Map.empty (Map.keys adjacency)

-- Every (excluder, excluded) pair of `exclusions` with a slot of `among` named
-- between its two.
crowdedPairs :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> [(SlotName.SlotName, SlotName.SlotName)]
crowdedPairs among slots =
  let declared = Map.keysSet slots
      between a b = Foldable.any (\name -> min a b < name && name < max a b) among
   in do
        (name, slot) <- Map.toList slots
        other <- foldMap Set.toList (exclusions declared slot)
        Monad.guard (between name other)
        pure (name, other)

-- CR 601.2c: what the joint check reads of one recipient beside the slots
-- holding it (`held`), as aimingsBy's signature, or the recipient itself where
-- it tells the recipient apart. Swapping two recipients alike here and held by
-- the same slots must change no slot's verdict in jointlyIllegalGiven:
--
-- - an exclusion reads only membership, which aimingsBy settles exactly between
--   two slots it deals next to each other, in name order, so a recipient also
--   held by a slot named between the two is `crowded`;
-- - a membersGauge bound reads how many of its gauge's members its count's
--   filter keeps, so a gauge member is classed by its own count (`valueOf` with
--   it alone bound), and the reader's members by their legality (`legalUnder`)
--   at every value the gauge could give it;
-- - a `together` reads each member's zone or its subtypes of the family, and a
--   `total` each member's weight;
-- - a Differing `together` reads only the values a member shares with another
--   candidate, and a `matched` slot's (matchedSlots) not at all, apartAiming
--   choosing them after the walk;
-- - a Sharing `together` is not read, sharingSplits having narrowed the slot to
--   members holding one value.
--
-- Proved by Parun.CostSpec's "Synthetic Wide Verdict", "Behold the Sinister
-- Six!" and "Scout for Survivors" groups and
-- cr-601-2f-under-hinata-an-excluded-slot-too-wide-to-walk-is-priced-on-3-forests--control
jointSignature :: GameState.GameState -> (TargetSlot.TargetSlot -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Integer) -> (Map.Map SlotName.SlotName Binding.Type.Binding -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Recipient.Recipient -> Either Recipient.Recipient (Maybe (Zone.Zone, Maybe PlayerId.PlayerId), [Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))], [Set.Set Subtype.Subtype], [Integer], [Maybe Integer], [Bool])
jointSignature gs valueOf legalUnder apart matched slots sets =
  let declared = Map.keysSet slots
      referent = aimedAt
      gauges = do
        (reader, slot) <- Map.toList slots
        Just (gauge, _) <- [membersGauge declared slots slot]
        pure (reader, slot, gauge)
      -- Each reader's legal referents at every value its gauge could give it.
      legalAt = Map.fromList (fmap (\(reader, slot, gauge) -> (reader, fmap (\k -> Set.map referent (legalUnder Map.empty slot {TargetSlot.amount = Just (Quantity.Type.Literal k)})) [0 .. toInteger (Natural.length (Map.findWithDefault Set.empty gauge sets))])) gauges)
      -- Per Differing axis, the values two or more candidates hold.
      candidates = Set.map referent (Set.unions (Map.elems sets))
      sharedOn =
        Map.fromList
          ( do
              Just (Together.Differing axis) <- fmap TargetSlot.together (Map.elems slots)
              pure
                ( axis,
                  Map.keysSet
                    ( Map.filter
                        ((> 1) . Set.size)
                        ( Map.fromListWith
                            Set.union
                            ( do
                                c <- Set.toList candidates
                                v <- foldMap Set.toList (differingValues axis gs c)
                                pure (v, Set.singleton c)
                            )
                        )
                    )
                )
          )
   in \held r ->
        let heldSlots = Map.restrictKeys slots held
            crowded = Foldable.any (\(a, b) -> Set.member a held && Set.member b held) (crowdedPairs held slots)
            zone = if Foldable.any ((== Just Together.InOneZone) . TargetSlot.together) heldSlots then zoneHolding gs r else Nothing
            shares name axis = if Set.member name matched then Set.empty else Map.findWithDefault Set.empty axis sharedOn
            differing = do
              (name, Just (Together.Differing axis)) <- Map.toList (fmap TargetSlot.together heldSlots)
              pure (fmap (Set.intersection (shares name axis)) (differingValues axis gs r))
            subtyped = do
              Just (Together.OfChosenSubtype family) <- fmap TargetSlot.together (Map.elems heldSlots)
              pure (subtypesIn family gs r)
            weights = do
              Just (TotalCap.MkTotalCap weight _) <- fmap TargetSlot.total (Map.elems heldSlots)
              pure (weighing gs weight r)
            counted = fmap (\(_, slot, gauge) -> valueOf slot (Map.singleton gauge (Binding.toRecipients (Set.singleton r)))) (filter (\(_, _, gauge) -> Set.member gauge held) gauges)
            legality = do
              (reader, _, _) <- gauges
              Monad.guard (Set.member reader held)
              legal <- Map.findWithDefault [] reader legalAt
              pure (Set.member (referent r) legal)
         in if not (Set.disjoint held apart) || crowded then Left r else Right (zone, differing, subtyped, weights, counted, legality)

-- CR 601.2c: the counts each slot may be answered with, narrowed by its legal
-- set exactly as chooseTargets narrows the offer (announcedRange,
-- slotCapacities).
--
-- `announced` is CR 601.2b's X, or Nothing for a map measured before the
-- announcement (`unannounced` in legalSetsGiven): a slot whose count reads the
-- X then admits every count, since the announcement could still make any of
-- them.
aimingRanges :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural)
aimingRanges reader perspective source announced slots sets gs =
  let counting = countingBy reader perspective (Binding.fromChoices Map.empty announced Seq.empty) source gs
   in Map.intersectionWith (announcedRange counting announced) slots (slotCapacities counting announced slots sets gs)

-- CR 115.5 for an object re-aimed while it is on the stack: legalSets' sets,
-- judged from an ability's source permanent, less every recipient naming
-- @self@, the object on the stack. legalRecipients' gate cannot see it there.
-- (Parun.TargetSpec's "CR 115.5 Grip of Chaos never redraws the Guildmage's
-- ability onto itself")
withoutItself :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
withoutItself self = fmap (Set.filter (\recipient -> Recipient.objectOf recipient /= Just self))

-- One legal set per named slot; casting prompts with exactly this map. `source`
-- is the object the targeting is relative to: the spell object at cast, an
-- ability's source permanent.
--
-- `seed` is what the announcement ALREADY has bound before any target is
-- chosen: CR 601.2b's announced X (CR 602.2b for an activation), CR 603.2's
-- trigger bindings, or CR 707.10's copied decisions minus the targets CR
-- 707.10c is re-choosing.
--
-- `unannounced` is True only for a caller looking ahead of the ChooseX it
-- feeds; see legalRecipientsGiven.
legalSets :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
legalSets kind reader requirements perspective unannounced seed source slots gs =
  legalSetsGiven kind reader requirements (wholePools gs) perspective unannounced seed source slots

-- The same map on a board the caller already walked; see legalRecipientsGiven.
--
-- TWO PASSES, because one slot's legal set may depend on another's, through its
-- pool (ZoneScope.InSlot), its CR 202.3 computed bound or its filter: the first
-- answers every slot under the seed alone, the second re-answers only the
-- dependent ones against the first. CR 601.2c states no order among targets, so
-- a dependent slot is offered the UNION over the answers the slot it names
-- could still take, and selectionLegal judges the announcement as one act.
--
-- The second pass reads the FIRST pass's map and not its own, which is what
-- makes a chain of dependent slots terminate: a slot naming another dependent
-- slot reads an empty answer. No card writes one.
--
-- A slot whose BOUND names a sibling pays one bound evaluation per announcement
-- that sibling could make, up to subsetBudget, and one answer per distinct
-- value (`rebound` below).
legalSetsGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
legalSetsGiven kind reader requirements pools perspective unannounced seed source slots =
  let gs = Snapshot.state (board pools)
      answer bindings = legalRecipientsGiven kind reader requirements pools perspective unannounced bindings (Game.acquisitionFor reader source gs) source
      -- Map.union is left-biased, so a target slot's own answer wins over a
      -- seed entry that happened to share its name.
      independent = fmap (answer seed) slots
      widened = Map.union (fmap Binding.toRecipients independent) seed
      declared = Map.keysSet slots
      counting = countingBy reader perspective seed source gs
      -- CR 601.2b's X, where the announcement has made it: the seed's, and the
      -- zero an announcement naming none means (SlotCount.at) -- unknown only to
      -- a caller looking ahead of it.
      announcedX = if unannounced then Binding.amountOf Binding.variableX seed else Just (Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX seed))
      -- A bound naming a sibling is answered once per way ONE announcement
      -- could bind each sibling it names (CR 601.2c): every subset of the
      -- sibling's candidates at every size its count allows.
      --
      -- Where a sibling's sizes are not finite here (finiteRange), a bare
      -- Members bound is answered from the values it can reach
      -- (membersBoundValues), and any other bound is left OPEN (openBound) and
      -- narrows nothing. selectionLegal's joint check judges the announcement
      -- exactly either way.
      rebound slot =
        let siblings = boundSiblings declared slot
            -- Where the slot's pool and filter read none of those siblings, its
            -- answer turns on the binding only through the bound's VALUE, so
            -- one answer per distinct value is the whole union.
            readsOtherwise =
              maybe False (\x -> Set.member x siblings) (scopeSlot (TargetSlot.pool slot))
                || not (Set.disjoint siblings (foldMap BoundSlots.boundSlots (TargetSlot.filter slot)))
            boundValue = boundValueUnder reader perspective unannounced source gs slot
            representatives bindingsList =
              if readsOtherwise
                then bindingsList
                else Map.elems (Map.fromListWith (\_ firstSeen -> firstSeen) (fmap (\bindings -> (boundValue bindings, bindings)) bindingsList))
         in case siblingAssignments counting announcedX slots independent siblings of
              Just assignments -> Set.unions (fmap (\x -> answer x slot) (representatives (fmap (\assigned -> Map.union (Map.fromList assigned) widened) assignments)))
              Nothing
                | Just values <- membersBoundValues counting announcedX boundValue widened declared slots independent slot ->
                    Set.unions (fmap (\k -> answer widened slot {TargetSlot.amount = Just (Quantity.Type.Literal k)}) values)
              Nothing -> legalRecipientsGiven kind reader requirements pools perspective True (Map.delete openSlot widened) (Game.acquisitionFor reader source gs) source slot {TargetSlot.amount = fmap (const openBound) (TargetSlot.amount slot)}
      dependent = fmap rebound (Map.filter (secondPass declared) slots)
      -- A FILTER naming a sibling, answered against every candidate the sibling
      -- could take at once and joined to the first pass: Glyph of Delusion's
      -- "target creature that target Wall blocked" reads the Wall positively,
      -- so the seed alone admits nothing, while "another" reads it negatively,
      -- so the seed alone is already the wider answer. The joint check narrows
      -- either
      -- (glyph-of-delusion-counts-the-power-of-the-creature-its-wall-blocked).
      filtered = Map.mapWithKey (\name slot -> Set.union (Map.findWithDefault Set.empty name independent) (answer widened slot)) (Map.filter (filterNamesSibling declared) slots)
   in -- Map.unions is left-biased, so the second pass wins wherever it answered.
      Map.unions [dependent, filtered, independent]

-- Every way ONE announcement could bind these siblings (CR 601.2c): each
-- sibling's candidates in `sets`, every subset at every size finiteRange allows
-- it. Nothing where any sibling's sizes are not finite there.
siblingAssignments :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Maybe [[(SlotName.SlotName, Binding.Type.Binding)]]
siblingAssignments counting announced slots sets siblings =
  let optionsOf sibling = do
        let candidates = Map.findWithDefault Set.empty sibling sets
        sizes <- Map.lookup sibling slots >>= finiteRange counting announced (Natural.length candidates) . TargetSlot.count
        pure (fmap (\subset -> (sibling, Binding.toRecipients subset)) (Foldable.concatMap (\size -> subsetsOfSize size candidates) sizes))
   in fmap sequenceA (traverse optionsOf (Set.toList siblings))

-- The sizes one announcement could name a slot of this count at, among this
-- many candidates, given CR 601.2b's X where it has been announced -- Nothing
-- where the count has no finite ceiling ("any number", an X not yet announced),
-- or where the subsets of those sizes outnumber subsetBudget.
finiteRange :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> Natural.Type.Natural -> SlotCount.SlotCount -> Maybe [Natural.Type.Natural]
finiteRange counting announced candidates count =
  let readsX = case count of
        SlotCount.AnnouncedX -> True
        SlotCount.UpToAnnouncedX -> True
        SlotCount.Printed _ -> False
        SlotCount.Computed _ -> False
      known = if readsX then announced else Just 0
      sizes range most = [TargetCount.least range .. min most candidates]
      within sizes_ = if Foldable.sum (fmap (choose candidates) sizes_) <= subsetBudget then Just sizes_ else Nothing
   in do
        x <- known
        let range = SlotCount.at counting x count
        most <- TargetCount.most range
        within (sizes range most)

-- Every value a bare CR 202.3 `Members` bound over ONE sibling slot (the gauge)
-- can take across the announcements the gauge could make, or Nothing where the
-- slot is not that shape. Of n candidates m of which the count's filter keeps,
-- a gauge announced at sizes lo to hi (hi capped by CR 601.2d's division)
-- reaches exactly the integers from lo less the n - m non-matches up to hi
-- capped at m, so ONE evaluation over every candidate (m) answers it.
--
-- Exact only where nothing but the gauge's membership moves the value, so the
-- count's filter and the slot's pool, filter, count and division read no slot
-- of the announcement, and neither does the gauge; any other shape is left to
-- the subset search. `valueOf` evaluates the slot's bound under bindings, and
-- `base` is what the gauge is added to. (Parun.TargetSpec's "CR 601.2c past the
-- subset budget the sibling-count bound is answered exactly" and "CR 601.2d a
-- divided gauge's bound stops at the division")
membersBoundValues :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> (Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Integer) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> TargetSlot.TargetSlot -> Maybe [Integer]
membersBoundValues counting announced valueOf base declared slots sets slot = do
  (gauge, gaugeSlot) <- membersGauge declared slots slot
  let candidates = Map.findWithDefault Set.empty gauge sets
      total = toInteger (Natural.length candidates)
      (lo, most) = announcedRange counting announced gaugeSlot (Natural.length candidates)
      hi = toInteger (maybe most (min most) (divisionCap counting gaugeSlot))
  matching <- valueOf (Map.insert gauge (Binding.toRecipients candidates) base)
  pure (if toInteger lo > hi then [] else [max 0 (toInteger lo - (total - matching)) .. min hi matching])

-- The gauge, by name and slot, of a slot whose bound is the shape
-- membersBoundValues answers, or Nothing where it is any other.
-- Parun.AbilitySlotLintSpec's "no card writes a sibling bound only the capped
-- search answers" keeps every other shape folding over a sibling out of card
-- data.
membersGauge :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> TargetSlot.TargetSlot -> Maybe (SlotName.SlotName, TargetSlot.TargetSlot)
membersGauge declared slots slot = case TargetSlot.amount slot of
  Just (Quantity.Type.Count count)
    | Scope.OverBound _ gauge <- Count.Type.scope count,
      Aggregation.Members <- Count.Type.aggregation count -> do
        gaugeSlot <- Map.lookup gauge slots
        Monad.guard
          ( boundSiblings declared slot == Set.singleton gauge
              && Set.disjoint declared (BoundSlots.boundSlots (Count.Type.filter count))
              && Set.disjoint declared (foldMap QuantitySlot.allSlots (Maybe.maybeToList (SlotCount.quantity (TargetSlot.count slot)) <> Maybe.maybeToList (TargetSlot.divided slot)))
              && not (dependsOnSlot (TargetSlot.pool slot))
              && Set.disjoint declared (foldMap BoundSlots.boundSlots (TargetSlot.filter slot))
              && not (jointlyJudged declared gaugeSlot)
          )
        pure (gauge, gaugeSlot)
  _ -> Nothing

-- The value a slot's CR 202.3 computed bound takes under these bindings.
boundValueUnder :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> Bool -> ObjectId.ObjectId -> GameState.GameState -> TargetSlot.TargetSlot -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Integer
boundValueUnder reader perspective unannounced source gs slot bindings =
  Filter.slotAmount (slotContext reader perspective unannounced bindings (Game.acquisitionFor reader source gs) source (TargetSlot.amount slot) gs) Nothing

-- How many subsets legalSetsGiven's second pass enumerates for one sibling
-- before leaving the bound open, how many announcements jointlyFillableGiven
-- visits before answering fillable, and how many aimings
-- Parun.Engine.Cast.castAimable walks before its gate answers payable.
subsetBudget :: Natural.Type.Natural
subsetBudget = 1024

-- A bound no binding answers, so that a slot carrying it in place of its own is
-- matched with its bound OPEN -- Filter.boundUnannounced's reading, which needs
-- the slot to name a bound that evaluates to nothing. It reads the one object at
-- openSlot, which legalSetsGiven deletes from the bindings it matches it under.
openBound :: Quantity.Type.Quantity
openBound = Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot openSlot (Quantity.Type.Literal 0))

openSlot :: SlotName.SlotName
openSlot = SlotName.MkSlotName (Text.pack "openBound")

choose :: Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural
choose n k
  | k > n = 0
  | otherwise = div (Foldable.product [n - k + 1 .. n]) (Foldable.product [1 .. k])

-- Which slots the second pass re-answers: those whose POOL or whose CR 202.3
-- computed BOUND names a sibling. Against the seed alone such a bound measures
-- nothing (zero, or unanswerable), so the first pass would offer the slot
-- almost nothing; legalSetsGiven's `rebound` widens it and jointlyJudged
-- narrows the announcement back.
--
-- The FILTER's dependency is not here: legalSetsGiven's `filtered` widens it
-- once, against the union, rather than once per sibling announcement.
secondPass :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
secondPass declared slot =
  dependsOnSlot (TargetSlot.pool slot)
    || boundNamesSibling declared slot

filterNamesSibling :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
filterNamesSibling declared slot = not (Set.disjoint declared (foldMap BoundSlots.boundSlots (TargetSlot.filter slot)))

-- Does this slot's CR 202.3 computed bound read one of the announcement's OWN
-- slots?
boundNamesSibling :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
boundNamesSibling declared = not . Set.null . boundSiblings declared

-- WHICH of the announcement's slots this slot's bound reads.
-- QuantitySlot.allSlots is the reading half of the rename CR 700.2d applies to
-- the same field (Parun.Engine.Modal.instanceScope), so a bound this reports is
-- a bound that follows its mode's occurrence. The count's reads stay out: the
-- joint check judges which recipients, never how many, and siblingCountOffered
-- and selectionAdmitted judge a count reading a sibling.
boundSiblings :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
boundSiblings declared slot =
  Set.intersection declared (foldMap QuantitySlot.allSlots (Maybe.maybeToList (TargetSlot.amount slot) <> Maybe.maybeToList (TargetSlot.divided slot)))

-- CR 601.2c: a slot's count as offered before the siblings it reads are chosen
-- (Reap's "up to X"): Printed, spanning every value the count takes over the
-- announcements those siblings could make. Unchanged for a count reading none,
-- and "any number" where those announcements have no finite size or outnumber
-- subsetBudget. selectionAdmitted judges the count the chosen siblings give, so
-- an announced number no sibling choice backs is reversed (CR 601.2e)
-- (reap-counts-the-black-permanents-its-target-opponent-controls).
--
-- Unprinted: a sibling-counted slot whose count another slot's count reads, in
-- a chain or a loop, whose reader is offered too little.
-- Parun.AbilitySlotLintSpec's "no card writes a chained sibling count" keeps it
-- out of card data; the printed card that writes one deletes that lint and
-- enumerates the chain.
siblingCountOffered :: (Map.Map SlotName.SlotName Binding.Type.Binding -> Quantity.Type.Quantity -> Natural.Type.Natural) -> Natural.Type.Natural -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> TargetSlot.TargetSlot -> TargetSlot.TargetSlot
siblingCountOffered countingUnder x seed slots sets slot =
  let count = TargetSlot.count slot
      siblings = Set.intersection (Map.keysSet slots) (foldMap QuantitySlot.allSlots (SlotCount.quantity count))
      hull ranges = TargetCount.MkTargetCount (Foldable.minimum (fmap TargetCount.least ranges)) (fmap Foldable.maximum (traverse TargetCount.most ranges))
      under assigned = SlotCount.at (countingUnder (Map.union (Map.fromList assigned) seed)) x count
      -- No sibling announcement at all leaves the slot unfillable however it is
      -- counted, so the seed's count stands.
      offered = case siblingAssignments (countingUnder seed) (Just x) slots sets siblings of
        Just assignments
          | (visited, []) <- List.genericSplitAt subsetBudget assignments ->
              maybe (SlotCount.at (countingUnder seed) x count) hull (NonEmpty.nonEmpty (fmap under visited))
        _ -> TargetCount.anyNumber
   in if Set.null siblings then slot else slot {TargetSlot.count = SlotCount.Printed offered}

-- WHICH of the announcement's slots this slot's FILTER or bound reads: the two
-- reads of a sibling legalSetsGiven's second pass cannot narrow
-- (jointlyFillableGiven).
siblingReads :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
siblingReads declared slot =
  Set.union
    (Set.intersection declared (foldMap BoundSlots.boundSlots (TargetSlot.filter slot)))
    (boundSiblings declared slot)

-- Must this slot's answer be judged against what its SIBLING slots were
-- answered with (CR 601.2c)? legalSetsGiven's offer is a WIDENING of each such
-- read, so this is where the announcement narrows it:
--
-- - the POOL names a slot (dependsOnSlot; Dwell on the Past's "their
--   graveyard");
-- - the FILTER reads one, a printed "another" (Fall of the Hammer);
-- - the CR 202.3 computed BOUND names one (boundNamesSibling);
-- - `together` or `total` reads the slot's OWN other targets (togetherRefused,
--   totalRefused).
--
-- BoundSlots.boundSlots is the read half, so an atom that function does not
-- report is one this gate does not fire for.
--
-- `declared` is the ANNOUNCEMENT's own slot names. A filter naming one of CR
-- 603.2's trigger bindings (Harness the Storm's `thatSpell`) is deliberately
-- not a sibling read: they reach the joint check as `seed`. Dropping `declared`
-- reddens nothing, a triggered ability's announcement being re-derived under
-- the trigger's bindings either way.
jointlyJudged :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
jointlyJudged declared slot =
  dependsOnSlot (TargetSlot.pool slot)
    || filterNamesSibling declared slot
    || boundNamesSibling declared slot
    || Maybe.isJust (TargetSlot.together slot)
    || Maybe.isJust (TargetSlot.total slot)

-- Does this pool's candidate set depend on what another target slot is answered
-- with (CR 601.2c)?
dependsOnSlot :: Pool.Pool -> Bool
dependsOnSlot = Maybe.isJust . scopeSlot

-- The slot whose answer scopes this pool's candidates, if one does.
scopeSlot :: Pool.Pool -> Maybe SlotName.SlotName
scopeSlot pool = case pool of
  Pool.Creatures -> Nothing
  Pool.Players -> Nothing
  Pool.AnyTarget -> Nothing
  Pool.Permanents -> Nothing
  Pool.Spells -> Nothing
  Pool.Abilities -> Nothing
  Pool.SpellsAndPermanents -> Nothing
  Pool.SpellsAndAbilities -> Nothing
  Pool.PlayersAndPlaneswalkers -> Nothing
  Pool.PermanentsAnd _ -> Nothing
  Pool.CardsInGraveyard scope -> zoneScopeSlot scope
  Pool.CardsInExile -> Nothing
  Pool.CardsInAnte -> Nothing
  Pool.CardsInHand -> Nothing
  Pool.CardsInGraveyardAnd _ scope -> zoneScopeSlot scope

-- The slot a ZoneScope names, if it names one.
zoneScopeSlot :: ZoneScope.ZoneScope -> Maybe SlotName.SlotName
zoneScopeSlot scope = case scope of
  ZoneScope.Scoped _ -> Nothing
  ZoneScope.InSlot slot -> Just slot
  -- Unprinted: a target pool scoped to a controller as of a block, which
  -- would depend on its blocker slot too; FilterPositionLintSpec's "no card
  -- scopes a target pool to a controller as of a block" keeps it out.
  ZoneScope.ControllerOfBound slot _ -> Just slot
  -- Baked by splitPerPlayer: the player is fixed, so nothing depends on another slot.
  ZoneScope.BoundPlayer _ -> Nothing

-- CR 601.2c: the number a slot's COMPUTED count reads on this board, evaluated
-- against the SOURCE and the caller's perspective in slotContext's context with
-- no bound of its own, which keeps this non-circular.
--
-- `seed` is the announcement's own bindings, so a count can read what the
-- object already carries: Miasma Demon's reflexive "up to that many target
-- creatures" (CR 603.12) counts the cards its arming resolution discarded
-- (data/scenarios/resolve's "CR 603.12 whole card: Miasma Demon shrinks up to
-- as many creatures as discarded").
--
-- An id that has left the battlefield reads its last known information (CR
-- 608.2h; Parun.PlanechaseSpec's "CR 801.18 Grand Ossuary's dying creature's
-- controller ..."). A number the board cannot supply reads zero.
--
-- CR 601.2c fixes the determined number. Nothing stores it, and it holds anyway
-- because no reader of a count stands after the announcement window: the gates
-- run before it, selectionLegal runs on the board the offer was built from, and
-- the CR 707.10c / 115.7d re-target counts the recipients the object already
-- has (Resolve.Common.chooseNewTargetsFor).
countingBy :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> GameState.GameState -> Quantity.Type.Quantity -> Natural.Type.Natural
countingBy reader perspective seed source gs =
  Integer.toNaturalSaturating
    . Maybe.fromMaybe 0
    . Quantity.evaluate (Projection.viewWithLastKnownAnywhere gs) (slotContext reader perspective False seed (Game.acquisitionFor reader source gs) source Nothing gs) gs source

-- CR 601.2c: the number of targets a slot's own text fixes, for a slot that
-- requires at least one. Nothing for a range, an X and zero, whose number is an
-- announcement.
--
-- What CR 707.10c's re-choice offers a spell that became a copy of a card and
-- so announced nothing (Transcantation's ruling: "it stops having any
-- targets").
fixedCount :: TargetSlot.TargetSlot -> Maybe Natural.Type.Natural
fixedCount slot = case TargetSlot.count slot of
  SlotCount.Printed (TargetCount.MkTargetCount n (Just m)) | n == m && n > 0 -> Just n
  _ -> Nothing

-- CR 601.2c: the range of numbers this slot may be answered with on this board:
-- the printed count, narrowed by how many legal recipients there are. That
-- narrowing is the WHOLE ceiling for "any number of target ..."
-- (TargetCount.ceilingOn).
--
-- `x` is the value announced at CR 601.2b (SlotCount.at), a parameter because
-- the announcement is recorded nowhere on the board until after CR 601.2c.
-- Nothing is a gate asking before the announcement (countAt).
--
-- `capacity` is slotCapacities', how many of the slot's legal recipients ONE
-- announcement could name; `counting` is countingBy's.
announcedRange :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> TargetSlot.TargetSlot -> Natural.Type.Natural -> (Natural.Type.Natural, Natural.Type.Natural)
announcedRange counting x slot capacity =
  let count = countAt counting x (TargetSlot.count slot)
      ceiling_ = TargetCount.ceilingOn capacity count
   in (min (TargetCount.least count) ceiling_, ceiling_)

-- SlotCount.at under an X that may not be announced yet: Nothing gives a count
-- reading the X every number, since the announcement could still make any of
-- them (CR 601.2b).
countAt :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> SlotCount.SlotCount -> TargetCount.TargetCount
countAt counting x count = case (x, count) of
  (Nothing, SlotCount.AnnouncedX) -> TargetCount.anyNumber
  (Nothing, SlotCount.UpToAnnouncedX) -> TargetCount.anyNumber
  _ -> SlotCount.at counting (Maybe.fromMaybe 0 x) count

-- CR 601.2c: how many of each slot's legal recipients a single COHERENT
-- announcement could name, the number the count is measured against. For most
-- slots that is just how many candidates it has.
--
-- A ZoneScope.InSlot pool is offered the UNION over the graveyards of every
-- player the named slot could still take (legalSetsGiven), and those are
-- disjoint (CR 400.1), so its capacity is the sum of the `k` largest per-player
-- counts, where `k` is the most targets the named slot may be answered with.
--
-- Anything in the legal set that is in NO candidate player's graveyard is added
-- back whole: Pool.CardsInGraveyardAnd's partner is scoped by nothing.
--
-- The named slot's own capacity is its plain candidate count rather than
-- another pass through here, which is what makes this terminate.
--
-- A slot whose `together` asks for one zone is narrowed to the most of its
-- candidates one graveyard holds (data/scenarios/activate's Nullmage Advocate
-- case).
slotCapacities :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName Natural.Type.Natural
slotCapacities counting x slots sets gs =
  let legalOf name = Map.findWithDefault Set.empty name sets
      capacity name slot = min (scoped name slot) (min (togetherCapacity slot (legalOf name)) (totalCapacity slot (legalOf name)))
      -- TargetSlot's `total`: the most of the legal set that fit under the
      -- ceiling together, which is the lightest of them taken in order
      -- (totalRefused). A ceiling reading an X not yet announced (CR 601.2b)
      -- narrows nothing.
      totalCapacity slot legal = case TargetSlot.total slot of
        Just (TotalCap.MkTotalCap weight most)
          | Maybe.isJust x || Set.notMember Binding.variableX (QuantitySlot.allSlots most) ->
              let weights = List.sort (fmap (weighing gs weight) (Set.toList legal))
               in Natural.length (takeWhile (<= toInteger (counting most)) (drop 1 (scanl (+) 0 weights)))
        _ -> Natural.length legal
      -- TargetSlot's `together`: the most of the legal set one zone holds, plus
      -- whatever is in none, the most of it no two of which share a value, or
      -- the most of it one value or one subtype of the family is held by
      -- (togetherRefused); a Sharing slot's lone target shares with nothing.
      togetherCapacity slot legal = case TargetSlot.together slot of
        Nothing -> Natural.length legal
        Just Together.InOneZone ->
          let held =
                Map.fromListWith
                  (+)
                  ( do
                      Just zone <- fmap (zoneHolding gs) (Set.toList legal)
                      pure (zone, 1 :: Natural.Type.Natural)
                  )
              loose = Natural.length (Set.filter (Maybe.isNothing . zoneHolding gs) legal)
           in loose + Foldable.foldl' max 0 held
        Just (Together.Differing axis) -> mostApart (Maybe.mapMaybe (differingValues axis gs) (Set.toList legal))
        Just (Together.Sharing axis) -> max (min 1 (Natural.length legal)) (mostSharing (Maybe.mapMaybe (differingValues axis gs) (Set.toList legal)))
        Just (Together.OfChosenSubtype family) -> mostSharing (fmap (subtypesIn family gs) (Set.toList legal))
      scoped name slot =
        let legal = legalOf name
         in case scopeSlot (TargetSlot.pool slot) of
              Nothing -> Natural.length legal
              -- The scope names a slot this announcement does not declare: CR
              -- 603.2's trigger bindings reach a pool as `seed` and never as a
              -- slot. Nothing here can bound such a slot's answers.
              Just named -> case Map.lookup named slots of
                Nothing -> Natural.length legal
                Just namedSlot ->
                  let candidates = legalOf named
                      pids = Maybe.mapMaybe Recipient.playerOf (Set.toList candidates)
                      k = snd (announcedRange counting x namedSlot (Natural.length candidates))
                      per = List.sortBy (flip compare) (fmap (\pid -> Natural.length (Set.intersection legal (graveyardsOf [pid] gs))) pids)
                      elsewhere = Natural.length (Set.difference legal (graveyardsOf pids gs))
                   in elsewhere + Foldable.sum (take (Natural.toIntSaturating k) per)
   in Map.mapWithKey capacity slots

-- CR 601.2c's announcement over one slot map, split by WHO announces each slot
-- (CR 115.1; Cuombajj Witches) and asked of each such seat in turn.
--
-- ONE OFFER, many prompts. Every group is narrowed from the same `sets`, built
-- before any answer, so a later group is never offered less because an earlier
-- one answered; for a slot whose Filter reads its seat (SlotChooser.slot)
-- askChooser narrows to it. The joint check (selectionLegal, jointlyCoherent)
-- is still taken over the whole announcement afterwards.
--
-- The controller's slots go first, together (Ord on Maybe; CR 601.7b, CR
-- 602.3b), and the rest follow one by one, in the chooser's own order and then
-- the slot's, deterministic for a replay. One by one because each "of an
-- opponent's choice" is its own choice of opponent (CR 601.7a; Volcanic
-- Offering's ruling of 2014-11-07;
-- volcanic-offering-s-two-choices-go-to-two-different-opponents).
--
-- WHO a group's seat is reads the answers of the groups before it, where the
-- offer and every count read `seed` alone. A chooser naming a slot a LATER
-- group answers finds it unbound and asks nobody:
-- data/scenarios/target/cr-602-3b-mogg-assassin-s-second-target-is-chosen-by-the-first-target-s-controller.json
--
-- TWO object ids, and they differ on the ability roads. `oid` is the STACK
-- OBJECT, which a prompt names. `source` is CR 113.7's source of the ability,
-- which a computed count is evaluated against and the caller's selectionLegal
-- is handed (data/scenarios/target's "CR 113.7 an activated ability's computed
-- count reads the source's counters, not the ability's").
--
-- `seed` is the map the caller's legalSets and selectionLegal are handed.
--
-- Beside the announcement, the cards CR 406.4's draws picked out of piles,
-- which the caller reveals once paid for (drawFromPiles), and the seat that
-- announced each slot, which announceDivision asks.
--
-- `admitted` is the caller's selectionAdmitted, and `standing` what an attempt
-- since reversed drew (standingDraws), both for drawTargets.
chooseTargets :: (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool) -> Draws -> Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Set.Set ObjectId.ObjectId, Map.Map SlotName.SlotName PlayerId.PlayerId)
chooseTargets admitted standing reader pid oid source seed x slots sets = do
  let groups = Map.fromListWith Set.union (fmap (\(name, slot) -> (fmap (\chooser -> (SlotChooser.player chooser, name)) (TargetSlot.chooser slot), Set.singleton name)) (Map.toList slots))
  Foldable.foldlM
    ( \(chosen, drawn, seats) (named, mine) -> do
        seat <- chooserOf pid oid source (Map.unionWith Binding.mergeBinding (fmap Binding.toRecipients chosen) seed) named
        case seat of
          -- An "of an opponent's choice" slot with no opponent goes unanswered,
          -- which the callers' own gate then refuses (CR 601.2e, CR 602.2, CR
          -- 603.3d's removal).
          Nothing -> pure (chosen, drawn, seats)
          Just chooser -> do
            (answer, cards) <- askChooser admitted standing chosen reader pid chooser oid source seed x slots sets mine
            pure (Map.union chosen answer, Set.union drawn cards, Map.union seats (Map.fromSet (const chooser) mine))
    )
    (Map.empty, Set.empty, Map.empty)
    (Map.toAscList groups)

-- CR 115.1 with CR 601.2c: which seat announces the slot a chooser is on, or
-- the controller's slots.
--
-- A chooser's PlayerRef is read by Players.named, off `seed` with the earlier
-- choosers' targets (chooseTargets), and CR 608.2h's last-known controller
-- (Necrotic Plague's "its controller"). SEVERAL seats are a choice the
-- CONTROLLER makes (CR 801.5a's example); one seat is elided, and none leaves
-- the slots unanswered.
--
-- A relation's offer is Players.chooserOffer instead, for CR 801.5c: a seat
-- outside the controller's range chooses only where nobody in the relation is
-- in range. A seat that has left (CR 104.3a) never chooses: a relation passes
-- it over, and one a reference names is replaced (CR 800.4g, Players.standIns;
-- cr-800-4g-pandemonium-s-target-and-may-pass-to-another-opponent). The range
-- is Plane.rangePerspective of `source`, not the stack object `oid`, so a
-- planar source's reaches the whole table (CR 801.18).
chooserOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe (PlayerRef.PlayerRef, SlotName.SlotName) -> Game.Type.Game (Maybe PlayerId.PlayerId)
chooserOf controller oid source seed chooser = do
  gs <- State.get
  case chooser of
    Nothing -> pure (Just controller)
    Just (who, slot) -> Players.chooseOne controller oid (Just (OpponentPurpose.Announces slot)) (chooserSeats controller source seed (Just who) gs)

-- The seats a slot's chooser could be: the controller alone for the default.
chooserSeats :: PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe PlayerRef.PlayerRef -> GameState.GameState -> [PlayerId.PlayerId]
chooserSeats controller source seed chooser gs =
  let given = Players.resolution (\x -> Projection.controllerWithLastKnown x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) (\x -> Game.acquisitionOf x gs) (Binding.targetsOf seed) (Plane.rangePerspective source controller gs) controller gs
   in case chooser of
        Nothing -> [controller]
        Just (PlayerRef.Relative r) -> Players.chooserOffer controller gs r
        Just ref -> case Players.named given {Players.reaches = const True} gs ref of
          Just [seat] | Foldable.notElem seat (Game.stillPlaying gs) -> Players.standIns controller source seat gs
          _ -> Maybe.fromMaybe [] (Players.named given gs ref)

-- CR 601.2c / 608.2b: the seat that announced each slot whose chooser binds one
-- (`seats`, from chooseTargets), bound under that name, so CR 608.2b re-judges
-- the target against the player who chose it, whoever controls the spell now.
--
-- Unprinted: two slots binding their choosers under one name, of which this
-- would keep one; Parun.CardSpec's "no ability binds two target choosers under
-- one name" keeps it out of card data.
stampChoosers :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
stampChoosers slots seats =
  Map.union
    ( Map.fromList
        ( do
            (name, slot) <- Map.toList slots
            Just bound <- [SlotChooser.slot =<< TargetSlot.chooser slot]
            Just seat <- [Map.lookup name seats]
            pure (bound, Binding.toPlayer seat)
        )
    )

-- CR 601.2c's two announcements over ONE chooser's slots, in the rule's own
-- order: how many targets each variable slot gets, then the targets themselves.
--
-- A slot whose count is already fixed is not offered at the first prompt, and
-- the second is not raised when every slot's count is the number of recipients
-- it is offered. A count the prompt does not offer is an illegal announcement:
-- it binds the slot to the object itself, which CR 115.5 makes an illegal
-- target, so the callers' selectionLegal refuses it and CR 601.2e (602.2b)
-- rewinds, a trigger asking again (CR 603.3d). That is the web client's
-- withdrawal (Parun.Play.Protocol.withdrawalOf). A count the prompt offers but
-- the board's coherent range (slotCapacities) does not is clamped back into it.
--
-- `mine` is the slots THIS seat announces; `slots` and `sets` stay whole, since
-- slotCapacities resolves a ZoneScope.InSlot pool against the named slot
-- wherever it sits.
--
-- CR 406.4's "allowed to look at" is the CHOOSER's, but CR 109.5's "you" for a
-- computed count is the controller's. `oid` and `source` split as at
-- chooseTargets.
--
-- The answer is NOT validated here: that is `selectionLegal`'s, asked by the
-- callers that reverse an announcement (CR 601.2e, CR 602.2).
--
-- `earlier` is what the seats before this one announced, which drawTargets
-- reads.
askChooser :: (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool) -> Draws -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Set.Set ObjectId.ObjectId)
askChooser admitted standing earlier reader controller chooser oid source seed x slots sets mine = do
  gs <- State.get
  let decider = PlayerEffect.targetDecider chooser gs
      counting = countingBy reader (Just controller) seed source gs
      counted = fmap (siblingCountOffered (\bindings -> countingBy reader (Just controller) bindings source gs) x seed slots sets) slots
      most slot = TargetCount.most . SlotCount.at counting x . TargetSlot.count =<< Map.lookup slot counted
      -- CR 801.5a: a chooser names only what lies in their own range as well as
      -- the controller's, which `sets` already holds to.
      --
      -- CR 406.4's piles are for a card somebody chooses: a slot filled at
      -- random keeps each card, every legal target being equally likely.
      offered = Map.mapWithKey (\slot -> (if atRandom slot then id else piledOffer (most slot) (Just chooser) gs) . inChooserRange source chooser gs . chosenBySeat slot) sets
      selectionOf name = maybe TargetSelection.ByChoice TargetSlot.selection (Map.lookup name slots)
      atRandom = TargetSelection.drawn . selectionOf
      -- CR 601.2c: a slot whose Filter reads its own chooser (SlotChooser.slot)
      -- is offered what it admits with this seat bound, out of
      -- admittedListGiven's union.
      chosenBySeat slot = case Map.lookup slot slots of
        Just targetSlot
          | Set.member slot mine,
            Just bound <- SlotChooser.slot =<< TargetSlot.chooser targetSlot ->
              Set.intersection (admittedGiven reader (wholePools gs) (Just controller) False (Map.insert bound (Binding.toPlayer chooser) seed) (Game.acquisitionFor reader source gs) source targetSlot)
        _ -> id
      everyRange = Map.intersectionWith (announcedRange counting (Just x)) counted (slotCapacities counting (Just x) counted offered gs)
      ranges = Map.restrictKeys everyRange mine
      -- A number drawn at random is announced by nobody.
      numbered = Set.filter ((== TargetSelection.WithNumberAtRandom) . selectionOf) mine
      variable = Set.difference (Map.keysSet (Map.filter (uncurry (/=)) ranges)) numbered
      offers = Map.restrictKeys (Map.intersectionWith (\targetSlot legal -> (SlotCount.at counting x (TargetSlot.count targetSlot), legal)) counted offered) variable
  announced <-
    if Map.null offers
      then pure Map.empty
      else Game.choose (Prompt.AnnounceTargets decider chooser oid offers)
  -- CR 601.2c / 601.2d: one through the most this slot can hold, each target of a
  -- division getting at least one, every number equally likely; none where it
  -- can hold none. The number an attempt since reversed drew stands while it can.
  numbers <-
    fmap (Map.mapMaybe id)
      . Map.traverseWithKey
        ( \name (lo, hi) -> do
            let most_ = maybe hi (min hi) (divisionCap counting =<< Map.lookup name slots)
                least_ = max lo (min 1 most_)
                before = maybe 0 Natural.length (Map.lookup name standing)
            if before > 0 && before >= least_ && before <= most_
              then pure (Just before)
              else Game.drawSelection [least_ .. most_]
        )
      $ Map.restrictKeys ranges numbered
  let unoffered = Map.keys (Map.filter id (Map.intersectionWith (\(count, legal) n -> n < TargetCount.least count || n > TargetCount.ceilingOn (Natural.length legal) count) offers announced))
      counts =
        Map.filter (> 0) $
          Map.mapWithKey
            (\slot (lo, hi) -> max lo (min hi (Map.findWithDefault lo slot (Map.union numbers announced))))
            ranges
      asked = Map.intersectionWith (,) counts offered
      -- TargetSlot's `selection`: a slot randomness fills is drawn among every
      -- recipient it is offered, players and objects in one draw (Goblin Test
      -- Pilot's ruling: every legal target equally likely), and kept out of the
      -- chooser's prompt:
      -- data/scenarios/goblin-test-pilot-deals-2-damage-to-a-target-drawn-at-random-among-players-and-objects.json
      (random, decided) = Map.partitionWithKey (\name _ -> atRandom name) asked
      -- Every slot taking all it is offered admits one answer, so it is bound
      -- unasked. Should that answer fail the joint check, no other passes either.
      forced = Foldable.all (\(n, legal) -> Natural.length legal == n) decided
  case unoffered of
    slot : _ -> pure (Map.singleton slot (Set.singleton (Recipient.ToObject oid)), Set.empty)
    []
      | Map.null asked -> pure (Map.empty, Set.empty)
      | otherwise -> do
          let fixed = Map.union (fmap (\picks -> let n = Natural.length picks in (n, n)) earlier) (Map.union (fmap (\(n, _) -> (n, n)) asked) (Map.union (Map.map (const (0, 0)) ranges) everyRange))
          picked <- drawTargets admitted standing source slots fixed sets earlier random gs
          answered <-
            if forced
              then pure (fmap snd decided)
              else Game.choose (Prompt.ChooseTargets decider chooser oid decided)
          -- CR 601.2c: an answer naming what this seat was not offered, in a
          -- slot its offer narrowed to the seat (chosenBySeat), is illegal:
          -- selectionLegal judges the union, so it is refused here, the way an
          -- unoffered count is above.
          let strays = Map.keys (Map.filterWithKey (\slot picks -> maybe False (Maybe.isJust . (SlotChooser.slot <=< TargetSlot.chooser)) (Map.lookup slot slots) && not (Set.isSubsetOf picks (Map.findWithDefault Set.empty slot offered))) answered)
              answer = case strays of
                slot : _ -> Map.insert slot (Set.singleton (Recipient.ToObject oid)) answered
                [] -> answered
          -- CR 406.4's draw, taken before selectionLegal judges the announcement:
          -- the drawn card can be one the slot's Filter refuses, and CR 601.2e is
          -- what then reverses the casting.
          drawn <- traverse (drawFromPiles (Just chooser)) (Map.union picked answer)
          -- A face-down card a random slot drew is revealed with them.
          let unseen = Set.filter (\card -> not (Exile.mayChoose (Just chooser) card gs) && Maybe.isJust (Exile.pileOf card gs)) (Set.fromList (Maybe.mapMaybe Recipient.objectOf (Foldable.concatMap Set.toList picked)))
          pure (fmap fst drawn, Set.union unseen (foldMap snd drawn))

-- What randomness gave each random slot of an announcement since reversed (CR
-- 734.1): its targets, each with its share of a division drawn beside them, zero
-- where none was. Bookkeeping.drawnTargets' row.
type Draws = Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Type.Natural)

-- CR 601.2c: one chooser's random slots (`random`, each with its number of
-- targets and its legal ones), drawn one target at a time.
--
-- High Troller's rulings: the slots are drawn in the order the card specifies
-- (drawOrder), and a target that would leave a later one no legal target
-- can't be drawn, so each draw is among the targets that some legal
-- announcement, as `admitted` judges it, holds beside everything drawn and
-- announced (`earlier`) so far
-- (high-troller-never-draws-a-first-target-that-leaves-the-second-none).
-- `ranges` bounds how many targets every slot of the announcement takes. Where
-- no announcement is left, the draw is among them all and selectionLegal
-- refuses it.
--
-- A SEARCH, run only for an announcement with a slot judged beyond its own
-- legal set, over the aimings aimingsBy tells apart by those slots' members, and
-- capped at subsetBudget, past which a target is taken to be drawable: the
-- false draw is then refused with the announcement (CR 601.2e, 603.3d).
--
-- A target `standing` names is taken again without a draw while it can be:
-- docs/decisions/whether-a-cast-taken-back-after-its-mode-is-drawn-draws-again.md
drawTargets :: (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool) -> Draws -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> GameState.GameState -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
drawTargets admitted standing source slots ranges sets earlier random gs =
  let declared = Map.keysSet slots
      countReads slot = Set.intersection declared (foldMap QuantitySlot.allSlots (SlotCount.quantity (TargetSlot.count slot)))
      readsOf slot = Set.unions [siblingReads declared slot, Set.intersection declared (foldMap Set.singleton (scopeSlot (TargetSlot.pool slot))), countReads slot]
      settlesRole slot = maybe False settlesDefendingPlayer (TargetSlot.filter slot) && Maybe.isNothing (Defender.defendingPlayerOf Projection.viewWithLastKnownAnywhere source gs)
      judged = Map.filter (\slot -> jointlyJudged declared slot || settlesRole slot || not (Set.null (countReads slot))) slots
      involved = Set.union (Map.keysSet judged) (foldMap readsOf judged)
      telling = Set.unions (Map.elems (Map.restrictKeys sets involved))
      signature recipient = if Set.member recipient telling then Just recipient else Nothing
      completes partial =
        let held name = Map.findWithDefault Set.empty name partial
            remaining = Map.mapWithKey (\name legal -> Set.difference legal (held name)) sets
            left = Map.mapWithKey (\name (lo, hi) -> let n = Natural.length (held name) in (Natural.minusSaturating lo n, Natural.minusSaturating hi n)) ranges
            (visited, beyond) = List.genericSplitAt subsetBudget (aimingsBy id signature left remaining)
         in Foldable.any (admitted . Map.unionWith Set.union partial) visited || not (Foldable.null beyond)
      drawSlot picked name = case Map.lookup name random of
        Nothing -> pure picked
        Just (n, legal) ->
          let go taken
                | Natural.length taken >= n || Set.null (Set.difference legal taken) = pure taken
                | otherwise = do
                    let rest = Set.toAscList (Set.difference legal taken)
                        able = if Set.null involved then rest else filter (\r -> completes (Map.insert name (Set.insert r taken) (Map.union picked earlier))) rest
                        candidates = if Foldable.null able then rest else able
                        kept = filter (\r -> maybe False (Map.member r) (Map.lookup name standing)) candidates
                    next <- case kept of
                      again : _ -> pure (Just again)
                      [] -> drawOne name candidates
                    maybe (pure taken) (\r -> go (Set.insert r taken)) next
           in fmap (\taken -> Map.insert name taken picked) (go Set.empty)
      drawOne name candidates
        | fmap TargetSlot.selection (Map.lookup name slots) == Just TargetSelection.OfRandomController = do
            -- docs/decisions/which-opponents-a-random-target-s-random-controller-is-drawn-from.md
            let controlledBy r = Recipient.objectOf r >>= \oid -> Projection.controllerOf oid gs
            who <- Game.drawAmong Prompt.RandomPlayer (Set.toAscList (Set.fromList (Maybe.mapMaybe controlledBy candidates)))
            Game.drawAmong Prompt.RandomTarget (filter ((== who) . controlledBy) candidates)
        | otherwise = Game.drawAmong Prompt.RandomTarget candidates
   in Foldable.foldlM drawSlot Map.empty (drawOrder (fmap readsOf (Map.restrictKeys slots (Map.keysSet random))))

-- High Troller's ruling: "in the order specified on the card". A slot map keeps
-- no printed order, but a slot reads only those printed before it, so each
-- slot is put after the ones it reads; the order of slots reading neither each
-- other nor a common one makes no difference to what is drawn.
drawOrder :: Map.Map SlotName.SlotName (Set.Set SlotName.SlotName) -> [SlotName.SlotName]
drawOrder reading =
  let waiting = Map.keysSet reading
      free = Map.keys (Map.filterWithKey (\name on -> Set.null (Set.delete name (Set.intersection on waiting))) reading)
   in case free of
        [] -> Map.keys reading
        _ -> free <> drawOrder (Map.withoutKeys reading (Set.fromList free))

-- CR 734.1: what randomness gave an attempt at this cast or activation that was
-- reversed (Bookkeeping.drawnTargets).
standingDraws :: (ObjectId.ObjectId, Maybe (Acquisition.Acquisition, StackedAbility.StackedAbility)) -> GameState.GameState -> Draws
standingDraws key = Map.findWithDefault Map.empty key . Bookkeeping.drawnTargets . GameState.bookkeeping

-- standingDraws' writer: the random slots of `chosen`, with the shares of those
-- whose division was drawn. Nothing where no slot is random.
rememberDraws :: (ObjectId.ObjectId, Maybe (Acquisition.Acquisition, StackedAbility.StackedAbility)) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Type.Natural) -> GameState.GameState -> GameState.GameState
rememberDraws key slots chosen divisions gs =
  let drawn = Map.filter (not . Set.null) (Map.restrictKeys chosen (drawnSlots slots))
      shares name = if fmap TargetSlot.selection (Map.lookup name slots) == Just TargetSelection.WithNumberAtRandom then Map.findWithDefault Map.empty name divisions else Map.empty
      row = Map.mapWithKey (\name -> Map.fromSet (\r -> Map.findWithDefault 0 r (shares name))) drawn
      bookkeeping = GameState.bookkeeping gs
   in if Map.null row
        then gs
        else gs {GameState.bookkeeping = bookkeeping {Bookkeeping.drawnTargets = Map.insert key row (Bookkeeping.drawnTargets bookkeeping)}}

-- The slots randomness fills (TargetSlot.selection).
drawnSlots :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
drawnSlots = Map.keysSet . Map.filter (TargetSelection.drawn . TargetSlot.selection)

-- Whether a player's choice filled any slot of an announcement
-- (BecameTarget.chosen), which a draw at random (TargetSlot.selection) does
-- not: docs/decisions/which-targets-trigger-psychic-battle.md.
--
-- Unprinted: one announcement mixing a chosen slot with a random one, whose
-- random target this would count as chosen; Parun.CardSpec's "no ability mixes
-- a target drawn at random with a chosen one" keeps it out of card data.
playerChose :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool
playerChose slots chosen =
  not (Foldable.all Set.null (Map.withoutKeys chosen (drawnSlots slots)))

-- The players who selected one or more of an announcement's targets at random
-- (TargetSlot.selection), `seats` being chooseTargets'. A card CR 406.4 draws
-- out of a pile its chooser named is none
-- (docs/synthetic-readings/whether-a-target-drawn-from-a-face-down-pile-is-selected-at-random.md).
drewTargets :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set PlayerId.PlayerId
drewTargets slots seats chosen =
  let filled = Map.filter (not . Set.null) (Map.restrictKeys chosen (drawnSlots slots))
   in Set.fromList (Map.elems (Map.intersection seats filled))

-- CR 601.2d: each divided slot's announced division, asked once CR 601.2c's
-- targets are fixed. Asked of the seat that chose the slot's targets (`seats`,
-- from chooseTargets; the controller where it names none)
-- (grand-ossuary-s-counters-are-put-by-the-dead-creature-s-controller).
-- The total still counts from the controller's perspective (CR 109.5). Not
-- raised where only one division exists.
--
-- Nothing where an answer does not divide the total, or up to it, among exactly
-- those targets: an illegal announcement, which the cast and activation roads
-- reverse (CR 601.2e, 602.2b) and a trigger's placement removes (CR 603.3d).
-- The web client's withdrawal (Parun.Play.Protocol.withdrawalOf) is such an
-- answer (Parun.ProtocolSpec's "CR 734.1 a seat withdraws a spell at its
-- division").
--
-- A slot whose division is random (WithNumberAtRandom) is asked of nobody: each
-- way to give every target at least one is equally likely, the cuts between the
-- targets' shares being drawn. The one `standing` holds stands while it still
-- divides the total.
announceDivision :: Draws -> Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Type.Natural)))
announceDivision standing reader pid oid source seed slots seats chosen = do
  gs <- State.get
  let counting = countingBy reader (Just pid) seed source gs
      divide slot bound divider total targets
        | Natural.length (NonEmpty.tail targets) + 1 == total = pure (Just (Map.fromList (fmap (\r -> (r, 1)) (NonEmpty.toList targets))))
        | Foldable.null (NonEmpty.tail targets), bound == DivisionBound.Exactly = pure (Just (Map.singleton (NonEmpty.head targets) total))
        | fmap TargetSlot.selection (Map.lookup slot slots) == Just TargetSelection.WithNumberAtRandom = case Map.lookup slot standing of
            Just shares | divides (Dividing.Total total) targets shares -> pure (Just shares)
            _ -> do
              cuts <- drawCuts (Natural.length (NonEmpty.tail targets)) [1 .. Natural.minusSaturating total 1]
              let bounds = List.sort cuts
              pure (Just (Map.fromList (zip (NonEmpty.toList targets) (zipWith Natural.minusSaturating (bounds <> [total]) (0 : bounds)))))
        | otherwise = do
            let dividing = case bound of
                  DivisionBound.Exactly -> Dividing.Total total
                  DivisionBound.UpTo -> Dividing.UpTo total
            answer <- Game.choose (Prompt.ChooseDivision (Decide.deciderFor divider gs) divider oid dividing targets)
            pure (Monad.mfilter (divides dividing targets) (Just answer))
  fmap sequenceA $
    Map.traverseMaybeWithKey
      ( \slot (quantity, bound) -> case NonEmpty.nonEmpty (Set.toList (Map.findWithDefault Set.empty slot chosen)) of
          Nothing -> pure Nothing
          Just targets -> fmap Just (divide slot bound (Map.findWithDefault pid slot seats) (counting quantity) targets)
      )
      (Map.mapMaybe (\targetSlot -> fmap (\quantity -> (quantity, TargetSlot.dividedBound targetSlot)) (TargetSlot.divided targetSlot)) slots)

-- Up to `count` of `places`, each equally likely and dropped before the next.
drawCuts :: Natural.Type.Natural -> [Natural.Type.Natural] -> Game.Type.Game [Natural.Type.Natural]
drawCuts count places
  | count == 0 = pure []
  | otherwise = Game.drawSelection places >>= maybe (pure []) (\cut -> fmap (cut :) (drawCuts (count - 1) (List.delete cut places)))

-- CR 601.2d / 115.7f: does this answer hand out the Dividing among exactly
-- these targets, each at least one?
divides :: Dividing.Dividing -> NonEmpty.NonEmpty Recipient.Recipient -> Map.Map Recipient.Recipient Natural.Type.Natural -> Bool
divides dividing targets answer =
  Map.keysSet answer == Set.fromList (NonEmpty.toList targets)
    && Foldable.all (>= 1) answer
    && case dividing of
      Dividing.Total total -> Foldable.sum answer == total
      Dividing.UpTo total -> Foldable.sum answer <= total
      Dividing.Parts parts -> List.sort (Map.elems answer) == NonEmpty.toList parts

-- The division nobody chose: for CR 601.2d one to each target and the rest to
-- the first, all of it even where less may be; for CR 115.7f the parts in the
-- order offered. What a replay with no recorded answer reads; legal wherever
-- the total covers the targets, which CR 601.2d's own cap (divisionCap)
-- guarantees.
defaultDivision :: Dividing.Dividing -> NonEmpty.NonEmpty Recipient.Recipient -> Map.Map Recipient.Recipient Natural.Type.Natural
defaultDivision dividing targets =
  let rest = NonEmpty.tail targets
      whole total = Map.fromList ((NonEmpty.head targets, Natural.minusSaturating total (Natural.length rest)) : fmap (\r -> (r, 1)) rest)
   in case dividing of
        Dividing.Total total -> whole total
        Dividing.UpTo total -> whole total
        Dividing.Parts parts -> Map.fromList (zip (NonEmpty.toList targets) (NonEmpty.toList parts))

-- CR 601.2d: the most targets a divided slot may be announced with, each
-- receiving at least one. Nothing for an undivided slot.
divisionCap :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> TargetSlot.TargetSlot -> Maybe Natural.Type.Natural
divisionCap counting = fmap counting . TargetSlot.divided

-- CR 406.4's second half, taken over one slot's legal set as a prompt is built:
-- a card exiled face down that this chooser is not allowed to look at is
-- replaced by the PILE it sits in.
--
-- Each pile is offered once per card the slot may draw out of it -- the fewer
-- of the pile's size and the slot's most (`most`, Nothing for no maximum) -- so
-- a slot wanting two exiled cards can name one pile twice, CR 115.3 restricting
-- the card each draw names rather than the pile (Parun.ExileSpec's "CR 406.4 a
-- slot wanting two cards names one pile twice").
--
-- Legality is the card's (basePoolGiven's exile arm); only the ANNOUNCEMENT is
-- narrowed. Every caller that raises a prompt over a target set owes this call
-- -- Parun.Engine.Resolve.Common's chooseNewTargetsFor and changeTargetsFor are
-- the others -- or it would offer by name what the rule says may not be named.
--
-- Applied to the set the slot's Filter already narrowed, so a pile reaches the
-- offer only where at least one of its cards is a legal target (CR 601.2c;
-- Parun.ExileSpec's "Riftsweeper's printed face-up qualifier refuses the
-- foretold card even to alice, offering no pile in its place"). What the pile
-- stands FOR is not narrowed: drawFromPiles draws over the whole pile, and CR
-- 601.2e judges the card it drew.
--
-- The gate reads only what its chooser may see, by CR 406.3a: a face-down card
-- has no characteristics (Parun.Engine.Projection.View.baseCharacteristics), so
-- the only filters that can admit one ask about public facts -- who owns it (CR
-- 108.3), whether it is face down (the exile scenario "CR 406.3a the flashback
-- card exiled face down has no flashback to be targeted by").
piledOffer :: Maybe Natural.Type.Natural -> Maybe PlayerId.PlayerId -> GameState.GameState -> Set.Set Recipient.Recipient -> Set.Set Recipient.Recipient
piledOffer most perspective gs recipients =
  let pileFor recipient = do
        oid <- Recipient.objectOf recipient
        if Exile.mayChoose perspective oid gs
          then Nothing
          else Exile.pileOf oid gs
      named = Set.filter (Maybe.isNothing . pileFor) recipients
      piles = Set.fromList (Maybe.mapMaybe pileFor (Set.toList recipients))
      draws pile =
        let size = Natural.length (pileMembers perspective pile gs)
         in fmap
              (\n -> Recipient.ToPile PileDraw.MkPileDraw {PileDraw.pile = pile, PileDraw.ordinal = n})
              [1 .. maybe size (min size) most]
   in Set.union named (Set.fromList (Foldable.concatMap draws (Set.toList piles)))

-- CR 406.4: every pile an announcement named, replaced by the card a random
-- draw picked out of it, so nothing downstream ever meets a pile. A pile named
-- twice is drawn from twice, the second draw over the cards the first left.
--
-- Game.ask rather than Game.choose: randomness is not CR 104.4b's optional
-- action, so a loop containing a draw stays a loop of mandatory actions.
--
-- THE WHOLE PILE, and not the slot's legal set: rule 406.4 draws first and
-- selectionLegal judges after, so a drawn card the slot's Filter refuses makes
-- the announcement illegal (CR 601.2e). Narrowing here would weight the draw
-- towards the cards the chooser wanted. A trigger's placement re-asks instead
-- of reversing (CR 603.3d).
--
-- Elided at one member. An answer naming a card outside the pile falls back to
-- the first of them: the gates below would pass a card smuggled in from another
-- pile.
--
-- A draw out of a pile whose members have gone is DROPPED, leaving the answer
-- short by one target for selectionLegal to refuse (CR 601.2e). Keeping it
-- would record a pile as a target.
--
-- Answers the cards it drew too: CR 406.4 reveals them once the casting or
-- activation is paid for, which is Parun.Engine.Cast's and
-- Parun.Engine.Activate's to do
-- (docs/synthetic-readings/whether-a-target-drawn-out-of-a-face-down-pile-is-revealed.md),
-- so nobody sees the card during CR 601.2g-h.
drawFromPiles :: Maybe PlayerId.PlayerId -> Set.Set Recipient.Recipient -> Game.Type.Game (Set.Set Recipient.Recipient, Set.Set ObjectId.ObjectId)
drawFromPiles perspective picked = do
  let drawOf recipient = case recipient of
        Recipient.ToPile pileDraw -> Just (PileDraw.pile pileDraw)
        _ -> Nothing
      named = Set.filter (Maybe.isNothing . drawOf) picked
      wanted = Map.fromListWith (+) (fmap (\pile -> (pile, 1 :: Natural.Type.Natural)) (Maybe.mapMaybe drawOf (Set.toList picked)))
      -- Without replacement: the draws out of one pile are for one instance of
      -- "target", which CR 115.3 forbids naming one card twice.
      drawOut pile n = State.gets (pileMembers perspective pile) >>= Game.drawDistinct Prompt.RandomObject n
  drawn <- Map.traverseWithKey drawOut wanted
  let cards = Foldable.concat (Map.elems drawn)
  pure (Set.union named (Set.fromList (fmap Recipient.ToObject cards)), Set.fromList cards)

-- CR 406.4's pile itself: every exiled card this chooser may not name that
-- Parun.Engine.Exile.pileOf sorts into this pile, ascending by object id. Read
-- off the ZONE rather than off the slot's legal set: a card the Filter refuses
-- is in the pile like any other, and is judged after the draw (drawFromPiles).
pileMembers :: Maybe PlayerId.PlayerId -> Pile.Pile -> GameState.GameState -> [ObjectId.ObjectId]
pileMembers perspective pile gs =
  filter
    (\oid -> not (Exile.mayChoose perspective oid gs) && Exile.pileOf oid gs == Just pile)
    (Set.toList (GameState.exile gs))

-- CR 406.4's option for one exiled candidate: the card itself where the
-- chooser may look at it, else the whole face-down pile holding it.
pileOption :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
pileOption perspective candidate gs
  | Exile.mayChoose perspective candidate gs = Set.singleton candidate
  | otherwise = maybe (Set.singleton candidate) (\pile -> Set.fromList (pileMembers perspective pile gs)) (Exile.pileOf candidate gs)

-- One pick of `available` by `who`, Game.pickCounted's one ask. Where a
-- candidate is a face-down exiled card `who` may not look at, CR 406.4: each
-- candidate they may look at is offered by itself and each face-down pile as
-- the pile (Prompt.ChoosePile), a card then drawn out of it at random
-- (Prompt.RandomObject). Otherwise `byName`, through Game.chooseAmong. Both
-- elide at one option.
--
-- The pile offered, and drawn from, is its cards the instruction admits
-- (docs/decisions/a-resolution-time-draw-out-of-a-face-down-pile.md), so the
-- draw always names a pick.
--
-- Unprinted: an "up to" choice over face-down exiled cards is asked by name
-- through pickCounted's `several`. Face-down is board state, so no lint can
-- fence it.
onePiled :: ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt.Prompt ObjectId.ObjectId) -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game (Maybe ObjectId.ObjectId)
onePiled source earlier byName who available = do
  gs <- State.get
  let hidden candidate = not (Exile.mayChoose (Just who) candidate gs) && Maybe.isJust (Exile.pileOf candidate gs)
      pool = Set.fromList available
      offer = ListUtils.nubOrd (fmap (\candidate -> Set.intersection pool (pileOption (Just who) candidate gs)) available)
  if Foldable.any hidden available
    then do
      picked <- Game.chooseAmong (\decider asked offered -> Prompt.ChoosePile decider asked source offered earlier) who offer
      Monad.join <$> traverse (Game.drawAmong Prompt.RandomObject . Set.toAscList) picked
    else Game.chooseAmong byName who available

-- CR 601.2c: is this answer a legal filling of these slots? selectionAdmitted
-- checks each slot's count, offer and admission, a slot being absent only when
-- zero is a number it allows (CR 115.6); on top of that, the rule's
-- requirements are obeyed as far as any admitted answer could (demandsObeyed).
--
-- THE JOINT CHECK is selectionAdmitted's third conjunct: a slot that names
-- another was OFFERED the union over that slot's candidates (legalSetsGiven),
-- so membership in `sets` alone would let a caster take a card from one
-- player's graveyard while targeting another. The dependent slots
-- (jointlyJudged) are re-derived against `chosen` under `seed`, exactly as CR
-- 608.2b will at resolution.
--
-- A COUNT is measured against slotCapacities rather than against the union; the
-- joint check catches WHICH recipients were named, not how many.
--
-- `seed` is the announcement's OWN bindings, the same map the offer was
-- computed against (legalSets), joined UNDER the chosen targets, so the offer
-- and this re-check cannot disagree (Parun.TargetSpec's "CR 601.2c the joint
-- check re-derives a jointly judged slot against the announced X"). It must not
-- reach jointlyJudged's `declared`; see its haddock.
selectionLegal :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
selectionLegal kind reader requirements perspective seed source x slots sets chosen gs =
  let admitted = selectionAdmitted kind reader requirements perspective seed source x slots sets gs
   in admitted chosen && demandsObeyed kind requirements perspective source slots sets admitted chosen gs

-- selectionLegal less CR 601.2c's requirements: every rule and every
-- prohibition an announcement answers to.
selectionAdmitted :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool
selectionAdmitted kind reader requirements perspective seed source x slots sets gs chosen =
  let -- CR 601.2c: a count reading a sibling's target is the one that target
      -- gives (siblingCountOffered).
      counting = countingBy reader perspective (Map.union (fmap Binding.toRecipients chosen) seed) source gs
      caps = slotCapacities counting (Just x) slots sets gs
      slotLegal slot targetSlot =
        let legal = Map.findWithDefault Set.empty slot sets
            picked = Map.findWithDefault Set.empty slot chosen
            (_, hi) = announcedRange counting (Just x) targetSlot (Map.findWithDefault 0 slot caps)
            -- The count the slot DEMANDS, unnarrowed by the board, unlike the
            -- ceiling beside it: an announcement that cannot be filled is
            -- illegal and CR 601.2e reverses it. The only place an X announced
            -- (CR 601.2b) above what the board can supply is caught, since
            -- `fillableModes` ran before the value existed
            -- (data/scenarios/combat's "CR 601.2c announcing more X than there
            -- are creatures reverses the whole activation").
            demanded = TargetCount.least (SlotCount.at counting x (TargetSlot.count targetSlot))
            size = Natural.length picked
         in -- CR 601.2d: each target of a divided slot receives at least one, so
            -- an announcement naming more targets than the total is illegal
            -- (Rolling Thunder's ruling, "if X is 0, you can't choose any
            -- targets"; data/scenarios/divide's Rolling Thunder case). Judged
            -- here rather than narrowed out of the offer.
            Set.isSubsetOf picked legal && size >= demanded && size <= hi && Foldable.all (size <=) (divisionCap counting targetSlot)
   in Set.isSubsetOf (Map.keysSet chosen) (Map.keysSet sets)
        && Foldable.and (Map.elems (Map.mapWithKey slotLegal slots))
        && jointlyCoherentGiven kind reader requirements (wholePools gs) perspective False seed source slots chosen
        -- CR 802.2a: one defending player, whom the targets chose.
        && Foldable.all ((<= 1) . Set.size) (targetsChoseDefending source slots chosen gs)

-- CR 601.2c's requirements: does `chosen` obey as many of the effects saying a
-- Flagbearer, say, must be chosen (Parun.Engine.TargetRestriction.demands, Standard
-- Bearer's) as any announcement `admitted` accepts? A slot another seat chooses
-- (CR 115.1) does not count (data/scenarios/target's
-- standard-bearer-counts-only-the-targets-the-bound-player-chooses). Nor does a
-- slot filled at random
-- (docs/decisions/a-target-chosen-at-random-is-drawn-past-a-targeting-requirement.md).
--
-- Each slot's count is the one announced, which CR 601.2c fixes before the
-- targets are chosen, so an announcement of no targets obeys every requirement.
--
-- The aimer's controller is `perspective`, CR 113.8's activator, whoever
-- controls the source; no scenario observes it.
--
-- A SEARCH, taken only where `chosen` meets fewer requirements than the offer
-- could: the announcing player's slots are walked (aimingsBy), each aiming
-- merged with the other seats' answers and asked of `admitted`. A member of a
-- jointly judged slot is its own class, since the joint check tells it apart
-- (standard-bearer-holds-out-for-a-pair-the-joint-check-admits); the rest are
-- classed by which requirements they meet. A triggered ability is not bound
-- (Standard Bearer's ruling) by the rows' `kind`, and a changed or copied
-- target is not because neither road asks selectionLegal.
demandsObeyed :: StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
demandsObeyed kind requirements perspective source slots sets admitted chosen gs =
  let rowsInForce = TargetRestriction.rows gs
      b = Snapshot.whole gs
      aimerView = (Projection.viewOfObjectGiven (Snapshot.projected b) (Snapshot.grants b) source gs) {Filter.controller = perspective}
      required = TargetRestriction.demands (Snapshot.projected b) (Snapshot.grants b) (Snapshot.playerRowsOf b) rowsInForce kind requirements aimerView gs
      own = Map.keysSet (Map.filter (\slot -> Maybe.isNothing (TargetSlot.chooser slot) && not (TargetSelection.drawn (TargetSlot.selection slot))) slots)
      met recipients = Foldable.length (filter (\demand -> Foldable.any demand (Set.toList recipients)) required)
      score selection = met (Set.unions (Map.elems (Map.restrictKeys selection own)))
      held = score chosen
      ownSets = Map.restrictKeys sets own
      declared = Map.keysSet slots
      joint = Map.keysSet (Map.filter (jointlyJudged declared) slots)
      signature recipient =
        ( if Foldable.any (\name -> Set.member name joint && Set.member recipient (Map.findWithDefault Set.empty name ownSets)) (Set.toList own) then Just recipient else Nothing,
          fmap (\demand -> demand recipient) required
        )
      ranges = Map.fromSet (\name -> let n = Natural.length (Map.findWithDefault Set.empty name chosen) in (n, n)) own
      others = Map.withoutKeys chosen own
      better = filter (\selection -> score selection > held && admitted selection) (fmap (\aiming -> Map.union aiming others) (aimingsBy id signature ranges ownSets))
   in Foldable.null rowsInForce
        || Foldable.null required
        || held >= met (Set.unions (Map.elems ownSets))
        || Foldable.null better

-- CR 601.2c's JOINT CHECK on its own: every jointly judged slot re-derived
-- against what the whole announcement chose, under `seed`, exactly as CR 608.2b
-- will at resolution, so a selection this admits is not one resolution then
-- drops. Counts are selectionLegal's; the CR 707.10c / 115.7d re-target has
-- none to judge.
jointlyCoherent :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
jointlyCoherent kind reader requirements perspective seed source slots chosen gs = Foldable.all Set.null (jointlyIllegal kind reader requirements perspective seed source slots chosen gs)

-- The same check, answering WHICH chosen recipients it refuses, per jointly
-- judged slot. CR 115.7d's re-target needs the set rather than the verdict: an
-- unchanged target already refused before the change may stand.
jointlyIllegal :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
jointlyIllegal kind reader requirements perspective seed source slots chosen gs =
  jointlyIllegalGiven kind reader requirements (wholePools gs) perspective False seed source slots chosen

-- The same answers on a board the caller already walked -- see
-- legalRecipientsGiven, whose `unannounced` this passes through.
jointlyCoherentGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool
jointlyCoherentGiven kind reader requirements pools perspective unannounced seed source slots chosen = Foldable.all Set.null (jointlyIllegalGiven kind reader requirements pools perspective unannounced seed source slots chosen)

-- By object, as CR 608.2b's own re-check (stillLegalAlone) is, since CR 115.7d's
-- unchanged targets may be tagged as they were when chosen.
jointlyIllegalGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
jointlyIllegalGiven kind reader requirements pools perspective unannounced seed source slots chosen =
  let gs = Snapshot.state (board pools)
      bindings = Map.union (fmap Binding.toRecipients chosen) seed
      refused slot targetSlot =
        let picked = Map.findWithDefault Set.empty slot chosen
         in Set.union
              (Recipient.withoutReferents picked (legalRecipientsGiven kind reader requirements pools perspective unannounced bindings (Game.acquisitionFor reader source gs) source targetSlot))
              (Set.union (togetherRefused (Game.acquisitionFor reader source gs) source targetSlot picked gs) (totalRefused (countingBy reader perspective seed source gs) targetSlot picked gs))
   in Map.mapWithKey refused (Map.filter (jointlyJudged (Map.keysSet slots)) slots)

-- CR 601.2c: the targets a slot's `together` refuses as a whole: every one of
-- them, since no one of them is the illegal one. One zone has nothing left to
-- re-check at CR 608.2b, a card leaving its graveyard being illegal on its own
-- (CR 400.7). A lone target satisfies `Sharing` whatever it holds (V.A.T.S.'s
-- ruling, 2024-03-08). (data/scenarios/target's Behold the Sinister Six! and
-- V.A.T.S. cases)
--
-- An OfChosenSubtype slot is judged against the subtype `source` recorded
-- (announceChosenSubtype), each target on its own, once there is one; before
-- it, at the announcement, the targets must have one in common (the scenarios
-- named for Selective Snare).
togetherRefused :: Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient -> GameState.GameState -> Set.Set Recipient.Recipient
togetherRefused acquisition source slot picked gs = case TargetSlot.together slot of
  Nothing -> Set.empty
  Just Together.InOneZone
    | Set.size (Set.fromList (Maybe.mapMaybe (zoneHolding gs) (Set.toList picked))) > 1 -> picked
    | otherwise -> Set.empty
  Just (Together.Differing axis)
    | maybe False keptApart (traverse (differingValues axis gs) (Set.toList picked)) -> Set.empty
    | otherwise -> picked
  Just (Together.Sharing axis)
    | Set.size picked <= 1 || maybe False (not . Set.null . inCommon) (traverse (differingValues axis gs) (Set.toList picked)) -> Set.empty
    | otherwise -> picked
  Just (Together.OfChosenSubtype family) -> case ChosenSubtype.subtype . NonEmpty.head <$> Game.choiceWithLastKnown Chosen.Subtype acquisition source gs of
    Just chosen -> Set.filter (Set.notMember chosen . subtypesIn family gs) picked
    Nothing
      | Set.null picked || not (Set.null (sharedSubtypes family gs picked)) -> Set.empty
      | otherwise -> picked

-- CR 205.3: a target's subtypes of the family, off its CR 613 projection, so a
-- changeling has every creature type (CR 702.73a). None for a player.
subtypesIn :: SubtypeFamily.SubtypeFamily -> GameState.GameState -> Recipient.Recipient -> Set.Set Subtype.Subtype
subtypesIn family gs recipient = maybe Set.empty (\oid -> Set.filter (Subtype.Engine.inFamily family) (Filter.subtypes (Projection.viewOfObject oid gs))) (Recipient.objectOf recipient)

-- The subtypes of the family every one of these targets has; every subtype of
-- it for no target.
sharedSubtypes :: SubtypeFamily.SubtypeFamily -> GameState.GameState -> Set.Set Recipient.Recipient -> Set.Set Subtype.Subtype
sharedSubtypes family gs picked = case fmap (subtypesIn family gs) (Set.toList picked) of
  [] -> Set.fromList (filter (Subtype.Engine.inFamily family) Subtype.everyListed)
  held -> inCommon held

-- The values every one of these sets holds; none for no set.
inCommon :: (Ord v) => [Set.Set v] -> Set.Set v
inCommon sets = case sets of
  [] -> Set.empty
  first : rest -> Foldable.foldl' Set.intersection first rest

-- The most of these value sets one value is in.
mostSharing :: (Ord v) => [Set.Set v] -> Natural.Type.Natural
mostSharing sets = Foldable.foldl' max 0 (Map.fromListWith (+) (fmap (\v -> (v, 1)) (Foldable.concatMap Set.toList sets)))

-- CR 601.2c: the caster's choice of the subtype an OfChosenSubtype slot's
-- targets have in common, recorded on the spell for togetherRefused and
-- Filter.HasChosenSubtype. Selective Snare's ruling (2018-10-05) has the type
-- chosen before the targets; asked after them, among the types they share, the
-- same announcements are legal.
--
-- Unprinted: an OfChosenSubtype slot on an ability, or two on one spell.
-- Parun.AbilitySlotLintSpec's "no card writes an OfChosenSubtype slot outside a
-- spell's one" keeps them out of card data.
announceChosenSubtype :: PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()
announceChosenSubtype pid oid slots chosen =
  Foldable.for_ (Map.toList slots) $ \(name, slot) -> case TargetSlot.together slot of
    Just (Together.OfChosenSubtype family) -> do
      gs <- State.get
      let shared = sharedSubtypes family gs (Map.findWithDefault Set.empty name chosen)
      picked <- Game.chooseAmong (\decider who offered -> Prompt.ChooseSubtype decider who oid family (Just offered)) pid (Set.toAscList shared)
      Foldable.for_ picked $ \subtype -> State.modify' (\g -> Game.recordChoice Chosen.Subtype (Game.acquisitionOf oid g) (const (Just (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype pid subtype)))) oid g)
    _ -> pure ()

-- Whether no two of these value sets share a value: a group's members kept
-- apart on its Filter.differingOf axes.
keptApart :: (Ord v) => [Set.Set v] -> Bool
keptApart sets = Foldable.sum (fmap Set.size sets) == Set.size (Set.unions sets)

-- One target's values on a `Differing` or `Sharing` axis; see objectDiffering.
-- Nothing for a target with no name where names are kept apart (CR 201.2b), or
-- a player.
differingValues :: DifferentIn.DifferentIn -> GameState.GameState -> Recipient.Recipient -> Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
differingValues axis gs recipient = Recipient.objectOf recipient >>= objectDiffering (Set.singleton axis) gs

-- One object's values on a group's DifferentIn axes (Filter.differingOf), read
-- off the CR 613 projection, so a split card's two names count (CR 201.2a) and
-- a star's power is its characteristic-defining ability's number (CR 208.2a,
-- 604.3).
objectDiffering :: Set.Set DifferentIn.DifferentIn -> GameState.GameState -> ObjectId.ObjectId -> Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
objectDiffering axes gs oid = Filter.differingOf axes (Projection.viewOfObject oid gs)

-- The most of these value sets no two of which share a value. Exact: some
-- largest answer takes one member per value a member holds alone (swap any
-- other member holding it for that one), so only the members holding several
-- values none of those take need a search.
mostApart :: (Ord v) => [Set.Set v] -> Natural.Type.Natural
mostApart sets =
  let packing remaining = case remaining of
        [] -> 0
        s : more
          | Foldable.all (Set.disjoint s) more -> 1 + packing more
          | otherwise -> max (1 + packing (filter (Set.disjoint s) more)) (packing more)
   in let (alone, several) = List.partition ((<= 1) . Set.size) sets
          held = Set.unions alone
       in Natural.length (filter Set.null alone) + Natural.length held + packing (filter (Set.disjoint held) several)

-- CR 601.2c: the targets a slot's `total` refuses as a whole: every one of them
-- when their weights sum past its ceiling, at CR 608.2b too (stillLegalAmong;
-- data/scenarios/target's Fire Lord Sozin cases).
totalRefused :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient -> GameState.GameState -> Set.Set Recipient.Recipient
totalRefused counting slot picked gs = case TargetSlot.total slot of
  Just (TotalCap.MkTotalCap weight most)
    | Foldable.sum (fmap (weighing gs weight) (Set.toList picked)) > toInteger (counting most) -> picked
  _ -> Set.empty

-- TotalCap.weight's read for one target: against that object's own
-- projection, a player weighing nothing. A negative weight is unobserved, no
-- card capping a target set by anything but mana value (CR 202.3).
--
-- Unprinted: a weight comparing against its controller's number (CR 109.5)
-- would need the slot's perspective here; Parun.FilterPositionLintSpec's "CR
-- 109.5 no card compares against a player's number outside a contextIn
-- position" keeps it out of card data.
weighing :: GameState.GameState -> Quantity.Type.Quantity -> Recipient.Recipient -> Integer
weighing gs weight recipient = case Recipient.objectOf recipient of
  Nothing -> 0
  Just oid -> Maybe.fromMaybe 0 (Quantity.evaluate (Projection.fullView gs) (Filter.contextIn gs Nothing (Just oid)) gs oid weight)

-- CR 400.1: the zone holding a recipient's object, a player's own zone named
-- with its owner (CR 400.3) and a shared one alone. Nothing for a player.
zoneHolding :: GameState.GameState -> Recipient.Recipient -> Maybe (Zone.Zone, Maybe PlayerId.PlayerId)
zoneHolding gs recipient = do
  oid <- Recipient.objectOf recipient
  obj <- Game.lookupObject oid gs
  let zone = Object.zone obj
  pure (zone, if Zone.shared zone then Nothing else Just (Object.owner obj))

-- CR 601.2c: is there ONE announcement that fills every slot at once, rather
-- than a minimum each slot can meet by itself? Fall of the Hammer on a board of
-- one creature fills each slot alone and has no announcement at all, and
-- offering such a mode is what CR 700.2a forbids.
--
-- Reads the sibling reads a FILTER ("another") and a CR 202.3 computed BOUND
-- make, both of which legalSetsGiven's second pass OVERSTATES. The POOL's is
-- slotCapacities'.
--
-- A SEARCH: the slots a reader names are assigned every subset of every size
-- their own count could be announced at, and an assignment passes when every
-- reading slot then still has its own minimum available (and, where a reader
-- was itself assigned, holds what it was assigned).
--
-- EVERY SIZE rather than just the minimum, because "another" is narrowest at
-- the maximum and a bound counting the named slot's members is widest there. A
-- slot counted by CR 601.2b's X is searched at every X (Parun.TargetSpec's "CR
-- 601.2b a sibling-count bound over X targets is searched at every X").
--
-- A lone reader whose bound is a bare Members count is answered EXACTLY first,
-- from membersBoundValues, with no search (Parun.TargetSpec's "CR 601.2c a pair
-- of victims must share one count, past the cap too"; for a modal trigger,
-- synthetic-wide-muster-offers-only-its-legal-mode-on-a-wide-board). Any other
-- shape is searched, CAPPED at subsetBudget assignments, past which the mode is
-- judged fillable: a false offer selectionLegal reverses with nothing changed
-- (CR 601.2e, 734.1; Parun.TargetSpec's "CR 601.2c past the cap a non-Members
-- sibling-count mode is offered, and the attempt is reversed").
--
-- Unprinted: an exact answer past the cap for a bound folding over a sibling in
-- any shape but membersGauge's (another aggregation, a filter or pool reading
-- the sibling, a gauge that is itself a reader), which CR 700.2e's other
-- chooser and CR 603.3c's modal trigger could observe.
-- Parun.AbilitySlotLintSpec's "no card writes a sibling bound only the capped
-- search answers" keeps it out of card data.
jointlyFillableGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool
jointlyFillableGiven kind reader requirements pools perspective seed source slots sets =
  let gs = Snapshot.state (board pools)
      declared = Map.keysSet slots
      reads_ = siblingReads declared
      readers = Map.filter (not . Set.null . reads_) slots
      -- The slots being ENUMERATED, a reader that is itself named included.
      named = Map.restrictKeys slots (foldMap reads_ readers)
      counting = countingBy reader perspective seed source gs
      announced = Binding.amountOf Binding.variableX seed
      demanded slot = TargetCount.least (countAt counting announced (TargetSlot.count slot))
      legalOf name = Map.findWithDefault Set.empty name sets
      -- The sizes ONE announcement could name this slot at, measured against
      -- slotCapacities rather than against the union.
      caps = slotCapacities counting announced slots sets gs
      sizesOf name slot =
        let (lo, hi) = announcedRange counting announced slot (Map.findWithDefault 0 name caps)
         in [lo .. hi]
      assignments =
        Foldable.foldr
          ( \(name, slot) rest -> do
              size <- sizesOf name slot
              option <- subsetsOfSize size (legalOf name)
              m <- rest
              pure (Map.insert name option m)
          )
          [Map.empty]
          (Map.toList named)
      coherent chosen =
        let bindings = Map.union (fmap Binding.toRecipients chosen) seed
            admits name slot =
              let legal = legalRecipientsGiven kind reader requirements pools perspective True bindings (Game.acquisitionFor reader source gs) source slot
               in Set.isSubsetOf (Map.findWithDefault Set.empty name chosen) legal
                    && Natural.length legal >= demanded slot
         in Foldable.and (Map.elems (Map.mapWithKey admits readers))
      -- Lazy, so only the visited prefix and one assignment past it are built.
      (visited, beyond) = List.genericSplitAt subsetBudget assignments
      exact = case Map.elems readers of
        [reader_] -> do
          values <- membersBoundValues counting announced (boundValueUnder reader perspective True source gs reader_) seed declared slots sets reader_
          pure (Foldable.any (\k -> Natural.length (legalRecipientsGiven kind reader requirements pools perspective True seed (Game.acquisitionFor reader source gs) source reader_ {TargetSlot.amount = Just (Quantity.Type.Literal k)}) >= demanded reader_) values)
        _ -> Nothing
   in Map.null readers || Maybe.fromMaybe (Foldable.any coherent visited || not (Foldable.null beyond)) exact

-- The subsets of exactly this size, ascending.
subsetsOfSize :: (Ord a) => Natural.Type.Natural -> Set.Set a -> [Set.Set a]
subsetsOfSize n xs
  | n == 0 = [Set.empty]
  | otherwise = case Set.minView xs of
      Nothing -> []
      Just (h, t) -> fmap (Set.insert h) (subsetsOfSize (n - 1) t) <> subsetsOfSize n t

-- CR 700.2a/b: the modes an earlier choice bars `ability` of `source` from
-- choosing again, which "can't be chosen" exactly as an unfillable mode can't.
-- A source gone answers from its last known information (CR 113.7a), and
-- ThisTurn bars only a mode stamped with this turn's number. "Your" last combat
-- is that of `controller`, the ability's (CR 109.5).
rememberedModes :: (Acquisition.Acquisition, StackedAbility.StackedAbility) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
rememberedModes ability modal controller source gs =
  let chosenBefore = maybe Map.empty (Map.findWithDefault Map.empty ability) (Game.liveOrLastKnown Object.chosenModes LastKnown.chosenModes source gs)
      barred when = Map.keysSet (Map.filter (Foldable.any when) chosenBefore)
   in case Modal.memory modal of
        ModeMemory.NoMemory -> Set.empty
        ModeMemory.ObjectLifetime -> Map.keysSet chosenBefore
        ModeMemory.ThisTurn -> barred ((== TurnRegisters.turnNumber (GameState.turn gs)) . ModeChoice.turn)
        ModeMemory.YourLastCombat -> foldMap (\(began, _) -> barred ((== Just (LoggedEvent.group began)) . ModeChoice.combat)) (Game.lastCombat gs controller)

-- CR 700.2a/b: rememberedModes' writer, stamping `chosen` with this turn's
-- number and combat on `source`, or on its last known information once it is
-- gone (CR 113.7a;
-- genku-future-shaper-dying-with-four-others-still-makes-each-token-once).
rememberModes :: (Acquisition.Acquisition, StackedAbility.StackedAbility) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> ObjectId.ObjectId -> Seq.Seq ModeIndex.ModeIndex -> GameState.GameState -> GameState.GameState
rememberModes ability modal source chosen gs
  | Modal.memory modal == ModeMemory.NoMemory = gs
  | otherwise =
      let now = ModeChoice.MkModeChoice {ModeChoice.turn = TurnRegisters.turnNumber (GameState.turn gs), ModeChoice.combat = fmap LoggedEvent.group (Turn.combatBegan gs)}
          stamped = Map.fromList (fmap (\mi -> (mi, Set.singleton now)) (Foldable.toList chosen))
          remember = Map.insertWith (Map.unionWith Set.union) ability stamped
       in Game.overLiveOrLastKnown
            (\o -> o {Object.chosenModes = remember (Object.chosenModes o)})
            (\lk -> lk {LastKnown.chosenModes = remember (LastKnown.chosenModes lk)})
            source
            gs

-- CR 700.2a/b: every mode of `ability` may be chosen again, as if none had been.
forgetModes :: (Acquisition.Acquisition, StackedAbility.StackedAbility) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetModes ability =
  Game.overLiveOrLastKnown
    (\o -> o {Object.chosenModes = Map.delete ability (Object.chosenModes o)})
    (\lk -> lk {LastKnown.chosenModes = Map.delete ability (LastKnown.chosenModes lk)})

-- CR 700.2a: the mode indices every one of whose target slots can be filled.
-- Each slot is asked against slotCapacities, its own POOL's half, and then the
-- mode as a whole against jointlyFillableGiven, the FILTER and BOUND halves.
--
-- `extra` is the slots EVERY mode carries in addition to its own: CR 303.4a's
-- enchant slot, without which an Aura with no legal creature would be offered
-- for casting and then taken back (CR 601.2c, 601.2e). An ability passes
-- Map.empty.
fillableModes :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
fillableModes kind reader requirements perspective seed source extra modal gs =
  fillableModesGiven kind reader requirements (wholePools gs) perspective seed source extra modal

-- The same set on a board the caller already walked; see legalRecipientsGiven.
fillableModesGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set ModeIndex.ModeIndex
fillableModesGiven kind reader requirements pools perspective seed source extra modal =
  let ms = Foldable.toList (Modal.modes modal)
      fillable i m =
        if slotsFillableGiven kind reader requirements pools perspective seed source (Map.union extra (Mode.targetSlots m))
          then Just (ModeIndex.MkModeIndex i)
          else Nothing
   in Set.fromList (Maybe.mapMaybe (uncurry fillable) (zip [0 :: Natural.Type.Natural ..] ms))

-- CR 601.2c: does a mode's target slot read a slot only another mode
-- declares? Shadrix Silverquill's "each mode must target a different player".
crossModeReads :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
crossModeReads modal =
  let declared = Map.keysSet (Modal.Engine.allTargetSlots modal)
      crossReads m = not (Set.isSubsetOf (foldMap (siblingReads declared) (Mode.targetSlots m)) (Map.keysSet (Mode.targetSlots m)))
   in Foldable.any crossReads (Modal.modes modal)

-- CR 700.2b / 601.2c: the selections a modal TRIGGER may announce, of those
-- `Modal.selections` lists over `legal`: each one's chosen modes' targets
-- together admit one legal announcement. Nothing where not crossModeReads, so
-- fillableModes' one mode at a time already answers it:
-- shadrix-silverquill-asks-nothing-where-no-pair-can-target-different-players
--
-- Unprinted: a spell or activated ability whose modes exclude each other's
-- targets, which the cast and activation roads would need this weeding for
-- (CR 700.2a); Parun.AbilitySlotLintSpec's "no spell or activated ability
-- reads a sibling mode's target slot" keeps it out of card data.
announceableSelections :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> GameState.GameState -> Maybe [Seq.Seq ModeIndex.ModeIndex]
announceableSelections kind reader requirements perspective seed source modal legal selection gs =
  let announceable chosen = slotsFillableGiven kind reader requirements (wholePools gs) (Just perspective) seed source (Modal.Engine.modesTargetSlots chosen modal)
   in if crossModeReads modal
        then Just (filter announceable (Modal.Engine.selections legal selection))
        else Nothing

-- CR 115.6 / 601.2c: can these target slots be filled by one legal
-- announcement?
slotsFillableGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Bool
slotsFillableGiven kind reader requirements pools perspective seed source unannounced =
  let gs = Snapshot.state (board pools)
      counting = countingBy reader perspective seed source gs
      announced = Binding.amountOf Binding.variableX seed
      slots = maybe id (\p -> announcedSlots p source gs) perspective unannounced
      -- CR 601.2b's other FLOOR, the one `short` below cannot spell: a slot's
      -- CR 202.3 computed bound that reads a number the seed cannot supply
      -- states no bound at all rather than an unmeetable one (see
      -- Filter.boundUnannounced), since the question is whether SOME
      -- announcement makes the mode fillable. CR 601.2b names the modes before
      -- the X, so a cast and an activation ask before it exists.
      --
      -- A trigger's seed IS its announcement (TriggerPlacement.placeBorne),
      -- so a bound it cannot answer would be judged fillable here and admit
      -- nothing at CR 603.3d. No card can write one:
      -- Parun.AbilitySlotLintSpec's "every slot a triggered ability reads is
      -- bound for its condition, and every slot it declares is read" rejects
      -- it.
      sets = legalSetsGiven kind reader requirements pools perspective True seed source slots
      declared = Map.keysSet slots
      -- A slot judged against no sibling (jointlyJudged) is answered by its
      -- own legal set alone, whose size is then its capacity, and that size
      -- is asked only up to the floor: the first `floorOf slot` legal
      -- recipients are enough, and the rest are never judged.
      enough slot =
        let demand = floorOf slot
         in demand == 0
              || not (Foldable.null (List.genericDrop (demand - 1) (legalRecipientListGiven kind reader requirements pools perspective True seed (Game.acquisitionFor reader source gs) source slot)))
      -- CR 601.2d: each target of a divided slot gets at least one, so a total
      -- under the count's minimum leaves no legal announcement (data/scenarios'
      -- Captain America, First Avenger case "with only an equipment of mana
      -- value 0"). A total reading an X not yet announced (CR 601.2b) refuses
      -- nothing: a fence, no card pairing one with a minimum.
      divisible slot =
        (Maybe.isNothing announced && Foldable.any (Set.member Binding.variableX . QuantitySlot.allSlots) (TargetSlot.divided slot))
          || Foldable.all (floorOf slot <=) (divisionCap counting slot)
      -- CR 115.6 / 601.2c: a slot is unfillable when the board cannot supply
      -- the MINIMUM its count demands.
      --
      -- A mode whose every floor is zero is filled by announcing no
      -- target at all, which no sibling's filter or bound can refuse, so
      -- its slots are not judged even jointly.
      filled
        | Foldable.all ((== 0) . floorOf) slots = True
        | not (Foldable.all divisible slots) = False
        | not (Foldable.any (jointlyJudged declared) slots) = Foldable.all enough slots
        | otherwise =
            not (Foldable.or (Map.elems (Map.intersectionWith short slots (slotCapacities counting announced slots sets gs))))
              && jointlyFillableGiven kind reader requirements pools perspective seed source slots sets
      -- CR 601.2b: a slot counting the announced X demands no target until that
      -- announcement exists (countAt), and a seed's X where it holds one (CR
      -- 702.37f's turned-face-up trigger). A printed floor (Face.minimumX,
      -- CostComponent.VariableAtLeast) is not read here, so this gate is the
      -- looser one, and the announced X is judged again once named (above).
      --
      -- Measured against slotCapacities rather than the candidate count: a
      -- minimum no ONE graveyard can supply is a mode with no legal
      -- announcement.
      short slot capacity = capacity < floorOf slot
      floorOf slot = TargetCount.least (countAt counting announced (TargetSlot.count slot))
   in filled

-- CR 603.2: every target slot with its "that player" atoms baked against this
-- binding environment (Parun.Engine.Filter.bakeBound), which makes "target
-- creature that player controls" answerable. Applied at both of CR 115's
-- moments (CR 603.3d, CR 608.2b).
--
-- A REWRITE rather than a Context field, unlike the AMOUNT half (slotContext's
-- boundAmounts), which has to reach Parun.Engine.Quantity, a reader of a
-- Context and no bindings. A trigger's event bindings are fixed before the
-- ability is put on the stack, so nothing being chosen now can change them.
bakeSlots :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
bakeSlots players = fmap (bakeSlot players)

-- The slot's `amount` is baked beside its Filter: a Quantity names CR 603.2's
-- bindings through PlayerRef.InSlot as a Filter does through HeldByBound.
-- Unproven: no committed bound holds a PlayerRef.InSlot.
--
-- No object map: only the player half is baked here, so a HolderOfBound stays a
-- read of the slot.
bakeSlot :: Map.Map SlotName.SlotName PlayerId.PlayerId -> TargetSlot.TargetSlot -> TargetSlot.TargetSlot
bakeSlot players slot =
  slot
    { TargetSlot.filter = fmap (Filter.bakeBound players Map.empty Map.empty (const Nothing)) (TargetSlot.filter slot),
      TargetSlot.asCast = fmap (Filter.bakeBound players Map.empty Map.empty (const Nothing)) (TargetSlot.asCast slot),
      TargetSlot.amount = fmap (Quantity.bakeBound players Map.empty) (TargetSlot.amount slot),
      TargetSlot.divided = fmap (Quantity.bakeBound players Map.empty) (TargetSlot.divided slot),
      TargetSlot.total = fmap (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap (Quantity.bakeBound players Map.empty weight) (Quantity.bakeBound players Map.empty most)) (TargetSlot.total slot),
      -- CR 601.2c's count reads a Quantity of its own, so it is baked too: a
      -- perPlayer copy's count reads its own player
      -- (data/scenarios/target-per-player's "CR 601.2c Mysterious Stranger
      -- exiles a spell card from each graveyard with one and copies one").
      TargetSlot.count = SlotCount.mapQuantity (Quantity.bakeBound players Map.empty) (TargetSlot.count slot)
    }

-- CR 601.2c's "for each opponent, ... up to one target ... that player
-- controls" at announcement: every perPlayer slot replaced by one copy per
-- player its relation names from `controller` (CR 801.5a's range included,
-- which CR 801.18 lifts for a planar source: Plane.rangePerspective), each
-- under Modal.perPlayerSlot's name and baked against its own player.
--
-- Every copy is announced, its player's candidates or none: its count decides.
-- An "up to one" copy with nothing to target is asked nothing (askChooser). A
-- required one cannot be filled, so the mode is unfillable and the spell
-- uncastable or the trigger removed (CR 601.2c, 603.3d; Vaevictis Asmadi's
-- 2018-07-13 ruling). A copy whose computed count is zero for its player needs
-- no target and takes none. Parun.TargetPerPlayerSpec proves the first, the
-- target-per-player scenarios the others.
announcedSlots :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
announcedSlots controller source gs =
  splitPerPlayer (\_ each -> List.filter (PlayerRelation.holds (Game.teams gs) (PlayerSlot.players each) controller) (Players.table (Plane.rangePerspective source controller gs) gs))
    . fmap narrowedAsCast

-- announcedSlots as the announcement itself makes it, each slot drawn at random
-- where an effect has this controller's targets chosen randomly (High Troller,
-- PlayerEffect.targetsAtRandom). The gates before it read announcedSlots: who
-- picks a target changes none of what is legal.
--
-- A copy's new targets and changed ones are not announced, so they are still
-- chosen:
-- docs/decisions/whether-high-troller-draws-a-copys-new-targets.md
slotsToAnnounce :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
slotsToAnnounce controller source gs slots
  | Map.null slots || not (PlayerEffect.targetsAtRandom controller gs) = announcedSlots controller source gs slots
  | otherwise = fmap (\slot -> slot {TargetSlot.selection = TargetSelection.randomized (TargetSlot.selection slot)}) (announcedSlots controller source gs slots)

-- CR 601.2c: the slot with its asCast restriction in its filter. Only this
-- announcement holds the result; CR 608.2b's re-check and a changed target read
-- the slot off the face.
narrowedAsCast :: TargetSlot.TargetSlot -> TargetSlot.TargetSlot
narrowedAsCast slot = case TargetSlot.asCast slot of
  Nothing -> slot
  Just narrowing ->
    slot
      { TargetSlot.filter = Just (maybe narrowing (\printed -> Filter.Type.And [printed, narrowing]) (TargetSlot.filter slot)),
        TargetSlot.asCast = Nothing
      }

-- CR 802.2a: the defending player an announcement chose, for a source with no
-- attacking creature to resolve "defending player" by, recorded under
-- Binding.chosenDefendingPlayers for CR 608.2b's re-check. The targets settle
-- it (targetsChoseDefending), so it is elided rather than asked. Nothing is
-- stamped for an attacking source, whose defending player CR 508.5 already
-- fixes, nor when no target read against the role was chosen.
stampDefendingPlayers :: ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
stampDefendingPlayers source slots chosen gs bindings = case targetsChoseDefending source slots chosen gs of
  Just chosenBy | not (Set.null chosenBy) -> Map.insert Binding.chosenDefendingPlayers (Binding.toPlayers chosenBy) bindings
  _ -> bindings

-- CR 802.2a: the defending players controlling the chosen targets of the slots
-- that read the role (settlesDefendingPlayer), or Nothing for a source CR 508.5
-- resolves "defending player" by. The rule allows ONE, so selectionLegal
-- refuses an announcement where this holds two; at most one, it is the choice
-- the targets forced
-- (synthetic-two-front-rally-targets-one-defending-player-s-creatures).
targetsChoseDefending :: ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Maybe (Set.Set PlayerId.PlayerId)
targetsChoseDefending source slots chosen gs = case Defender.defendingPlayerOf Projection.viewWithLastKnownAnywhere source gs of
  Just _ -> Nothing
  Nothing ->
    let designated = Defender.designatedPlayers gs
     in Just
          ( Set.fromList
              ( do
                  (name, slot) <- Map.toList slots
                  Monad.guard (maybe False settlesDefendingPlayer (TargetSlot.filter slot))
                  recipient <- Set.toList (Map.findWithDefault Set.empty name chosen)
                  Just oid <- [Recipient.objectOf recipient]
                  Just pid <- [Projection.controllerOf oid gs]
                  Monad.guard (Foldable.elem pid designated)
                  pure pid
              )
          )

-- CR 802.2a: whether a slot filter demands that a target's controller be the
-- defending player, through its conjunctions alone, so that choosing the target
-- chooses that player. Under an Or or a Not the atom names nobody.
--
-- Unprinted: the atom in a target slot anywhere else, which would need the
-- choice asked; Parun.FilterPositionLintSpec's "CR 802.2a no card writes
-- ControlledByRole Defending in a target slot but as a conjunct" keeps it out
-- of card data.
settlesDefendingPlayer :: Filter.Type.Filter keyword -> Bool
settlesDefendingPlayer predicate = case predicate of
  Filter.Type.ControlledByRole PlayerRole.Defending -> True
  Filter.Type.And conjuncts -> Foldable.any settlesDefendingPlayer conjuncts
  _ -> False

-- CR 608.2b: the copies an announcement BOUND, read back off the binding names,
-- so each target is re-judged against the player it was chosen for. By name
-- rather than by relation: "that player" was fixed at CR 601.2c, whoever controls
-- the ability now.
boundCopies :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
boundCopies bound =
  let copies = Maybe.mapMaybe Modal.Engine.perPlayerOf (Set.toList bound)
   in splitPerPlayer
        (\slot _ -> fmap snd (filter (\(base, _) -> base == slot) copies))

-- Every perPlayer slot as its copies, one per player `playersOf` names.
splitPerPlayer :: (SlotName.SlotName -> PlayerSlot.PlayerSlot -> [PlayerId.PlayerId]) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
splitPerPlayer playersOf =
  let split name slot = case TargetSlot.perPlayer slot of
        Nothing -> Map.singleton name slot
        Just each ->
          Map.fromList
            (fmap (\pid -> (Modal.Engine.perPlayerSlot name pid, bakePerPlayer (PlayerSlot.slot each) pid slot)) (playersOf name each))
   in Map.unions . Map.mapWithKey split

-- One copy of a perPlayer slot, its "that player" baked to `pid`: bakeSlot's
-- Filter atoms, and the pool's "that player's graveyard" too
-- (ZoneScope.BoundPlayer).
--
-- The pool is baked HERE and not in bakeSlot, whose other callers bake a TARGET
-- player slot at CR 608.2b: there a ZoneScope.InSlot pool must keep reading the
-- re-validated binding, so a player who became an illegal target empties it.
bakePerPlayer :: SlotName.SlotName -> PlayerId.PlayerId -> TargetSlot.TargetSlot -> TargetSlot.TargetSlot
bakePerPlayer name pid slot =
  let baked = bakeSlot (Map.singleton name pid) slot
      bakeScope scope = case scope of
        ZoneScope.InSlot named | named == name -> ZoneScope.BoundPlayer pid
        _ -> scope
      bakePool pool = case pool of
        Pool.CardsInGraveyard scope -> Pool.CardsInGraveyard (bakeScope scope)
        Pool.CardsInGraveyardAnd partner scope -> Pool.CardsInGraveyardAnd partner (bakeScope scope)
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
   in baked {TargetSlot.pool = bakePool (TargetSlot.pool baked), TargetSlot.perPlayer = Nothing}

-- bakeSlots over a whole modal payload, for the caller that must bake BEFORE the
-- modes are chosen: CR 700.2b's mode selection asks which modes are fillable
-- (fillableModes), and an unbaked slot admits nothing, which would take a
-- perfectly fillable trigger off the stack under CR 603.3c.
bakeModal :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
bakeModal players modal =
  modal {Modal.modes = fmap (\m -> m {Mode.targetSlots = bakeSlots players (Mode.targetSlots m)}) (Modal.modes modal)}
