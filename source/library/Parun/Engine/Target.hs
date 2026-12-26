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
import qualified Parun.Engine.ActivationProhibition as ActivationProhibition
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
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
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivationProhibition as ActivationProhibition.Type
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Count as Count.Type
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
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpponentPurpose as OpponentPurpose
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.Pile as Pile
import qualified Parun.Types.PileDraw as PileDraw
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
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Together as Together
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Untargetable as Untargetable
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- CR 115: a target slot's legal recipients -- the set the slot itself admits
-- (admittedRecipients below), less every candidate rule 702 forbids TARGETING
-- (targetable below, where shroud, hexproof and the restrictions after them
-- live), less every candidate a CR 101.2 prohibition forbids to `kind`
-- (Parun.Engine.TargetRestriction, Dense Foliage's "spells"; resolved onto a
-- player, Autumn's Veil's), less CR 115.5's
-- one candidate, a spell or ability on the stack being an illegal target for
-- itself, and less every candidate outside the perspective's range of influence
-- (CR 801.4, inRangeGiven below).
--
-- `kind` is CR 115.1's kind of the spell or ability being aimed. It is not read
-- off `source`, which is the spell object both for a spell and for a triggered
-- ability of that spell (Elder Deep-Fiend's "when you cast this spell"), so
-- every caller names it: Cast a spell, Activate an activated ability, Engine a
-- triggered one, and Resolve.Slots.resolvingKind the object on the stack.
-- The data/scenarios/target/dense-foliage-* scenarios prove each road but CR
-- 707.10d's and CR 707.10e's (Resolve.Effect.copyRetargets), a regression
-- fence.
--
-- CR 115.5 is subtracted HERE and not in admittedGiven because it is a TARGETING
-- rule, exactly as rule 702's restrictions are: what an enchant slot admits (CR
-- 303.4c, Sba.stillLegalEnchant) asks no targeting question at all. Both of CR
-- 115's moments honour it, since both route through this function -- CR 601.2c's
-- choosing and CR 608.2b's re-validation.
--
-- ITS GATE IS THE RULE'S OWN WORDS, "on the stack": `source` is the object on the
-- stack only for a SPELL. A permanent's activated ability passes the source
-- PERMANENT, so this subtracts nothing there -- the right answer rather than a
-- happy accident, since the ability and not the permanent is the object CR 115.5
-- speaks of, so Prodigal Sorcerer may still ping itself.
--
-- An ability targeting ITSELF is excluded EARLIER, and not by declining to ask:
-- Activate.activateAbility and Engine.placeBorne mint the ability onto the stack
-- and then choose its targets against the snapshot they bound BEFORE minting it,
-- so the ability is absent from the state abilityRecipients draws the pool from.
-- CR 602.2a and CR 603.3d put the ability on the stack first, so that snapshot is
-- not the state those rules describe; the two differ by exactly the ability
-- object, which this rule would subtract anyway, so no board tells them apart.
--
-- THOSE TWO FACTS ARE COUPLED, and the coupling is why the snapshot must not be
-- "tidied" on its own. This function's gate reads `source`, which on the ability
-- path is the permanent and never on the stack -- so a caller moved to the
-- post-mint state without also being given the ability's own id would offer the
-- ability itself, which is a real CR 115.5 violation where the snapshot is only a
-- harmless deviation. Correcting it means a second frame here (the object ON THE
-- STACK, distinct from the object targeting is relative to) threaded through
-- legalSets, selectionLegal, chooseTargets, fillableModes and Resolve's CR 608.2b
-- re-check. Resolve.Common's re-aims (CR 115.7, 707.10c) are post-mint callers
-- holding that id, so they subtract it themselves (withoutItself).
-- data/scenarios/target's "CR 602.2a/115.5 Adric's ability is not offered its
-- own object among the abilities it may counter" fences the half-way state.
--
-- The two frames are SEPARATE, and keeping them apart is the whole point:
--
--   * `source` is the object the targeting is relative to -- the spell object at
--     cast, the source permanent for an ability. It frames only the printed
--     "another", carried as the Filter's own Not IsSource (#163), so that drops
--     whichever tag the Pool produced and re-validation sees the same rule
--     selection did.
--   * `perspective` is CR 109.5's "you", supplied by the caller. "A creature an
--     opponent controls" is a HeldBy Controller Opponent filter, and a player
--     candidate is narrowed by the same fold through the IsPlayer atom (#168).
--     It is the ability's CONTROLLER even where somebody else announces the
--     slot (TargetSlot.chooser, Cuombajj Witches): hexproof asks who controls
--     the ability (CR 702.11b), not who points it, so only chooseTargets'
--     prompt moves.
--
-- Deriving the perspective here as `Projection.controllerOf source` instead
-- returns Nothing once the source leaves the battlefield, making HeldBy Controller
-- vacuously False and the whole set empty -- so CR 608.2b's re-check would fizzle
-- an ability whose source was merely killed in response, when that rule says to
-- use last known information. The controller is knowable when the source is not,
-- because an ability is its own object on the stack: resolution-path callers read
-- it from that object's stamped owner (CR 113.8), and cast/activate-path callers
-- already hold the acting player.
--
-- Maybe, not PlayerId, matching Filter.MkContext's own field: Nothing is a
-- genuinely absent perspective, which leaves a player-referencing filter
-- vacuously False.
--
-- NO SLOT BINDINGS, which is what makes this the wrapper rather than the
-- primitive: a ZoneScope.InSlot pool asks what another slot holds, and this
-- entry point answers that it holds nothing. Empty is the honest answer for a
-- slot map that was never supplied, and it is the vacuous posture every
-- player-referencing question here takes. legalSets below is where the bindings
-- come from at CR 601.2c, and Parun.Engine.Resolve's stillLegalAmong calls are where
-- they come from at CR 608.2b; a caller with a slot-scoped pool and neither must
-- use legalRecipientsGiven directly.
--
-- The slot stands for every target requirement the spell or ability has
-- (requirementsOf).
legalRecipients :: StackObjectKind.StackObjectKind -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> Set.Set Recipient.Recipient
legalRecipients kind perspective source slot gs =
  legalRecipientsGiven kind Nothing [slot] (wholePools gs) perspective False Map.empty (Game.acquisitionOf source gs) source slot gs

-- CR 115.1: every target requirement a spell or ability could have, in every
-- mode, beside `extra` (CR 303.4a's enchant slot) -- what Wall of Shadows'
-- "can target only Walls" asks of it (Parun.Engine.TargetRestriction.canTargetOnlyMatching).
-- A list, since two modes may name their slots alike. Every announcement-side
-- entry point takes it after `reader`.
requirementsOf :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Modal.Modal card ability -> [TargetSlot.TargetSlot]
requirementsOf extra modal = Map.elems extra <> Foldable.concatMap (Map.elems . Mode.targetSlots) (Modal.modes modal)

-- The same set given the Pools of a board the CALLER has already walked:
-- threading them in is what makes the whole ENUMERATION take one projection,
-- one control-grant walk (#716) and one set of base pools (#1073) rather than
-- one per slot per ability per permanent. The wrapper above hoists per CALL, and
-- Action.legalActions' mode-fillability gate calls it once per permanent.
--
-- It changes no answer, for the reason at Projection.projectGiven: the board is
-- a snapshot of one GameState, and both this and its caller are pure functions
-- of the same one.
--
-- Every field stays a THUNK here. `pcs` the caller has usually already forced,
-- but `sourceView` below must not become strict -- see its own note.
--
-- `bindings` is the ANNOUNCEMENT's whole binding environment -- what its other
-- slots hold, which a ZoneScope.InSlot pool is resolved against (see
-- graveyardRecipients), plus the NUMBERS the announcement holds -- CR 603.2's
-- event amount and CR 601.2b's X alike -- which a CR 202.3 computed bound reads
-- (see slotContext). A whole Binding rather than the recipients alone because the
-- second half is not a recipient at all.
--
-- `unannounced` is CR 700.2a's fillability gate saying it is asking ahead of the
-- announcement, and the only thing it changes is that a computed bound reading a
-- number the seed cannot supply states no bound rather than an unmeetable one
-- (Filter.boundUnannounced), as does a filter reading an X the seed does not
-- hold (Filter.xUnannounced). True at the call sites that ask AHEAD of the
-- announcement -- fillableModesGiven's, which is where the argument for it lives,
-- and Parun.Engine.Activate's two pre-X maps (candidateSlotsGiven and
-- activateAbility's lookahead), plus Parun.Engine.Cast.castAimable, which is the
-- cast road's twin of those; False everywhere else, which leaves such a bound
-- vacuously False. That is right at CR 601.2c and CR 608.2b, where the
-- announcement is made and answers it.
legalRecipientsGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> Set.Set Recipient.Recipient
legalRecipientsGiven kind reader requirements pools perspective unannounced bindings acquisition source slot gs =
  Set.fromDistinctAscList (legalRecipientListGiven kind reader requirements pools perspective unannounced bindings acquisition source slot gs)

-- The same recipients ascending, as a LAZY list: fillableModesGiven asks only
-- whether a slot's floor is met, and stops at the floor's last recipient
-- rather than judging every candidate (#1448).
legalRecipientListGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> [Recipient.Recipient]
legalRecipientListGiven kind reader requirements pools perspective unannounced bindings acquisition source slot gs =
  -- The SAME thunk both halves read, so the whole-board projection is taken at
  -- most once per slot even when this is reached through the wrapper above, and
  -- once per enumeration when it is not (admittedGiven's own note).
  let Snapshot.MkSnapshot {Snapshot.projected = pcs, Snapshot.grants = grants} = board pools
      -- CR 115.5's gate, hoisted out of the fold: one scan of the stack per
      -- slot rather than one per candidate.
      sourceOnStack = Foldable.elem source (Game.allStacks gs)
      -- CR 702.11d's "[quality] spells ... or abilities ... from [quality]
      -- sources" -- the SOURCE's characteristics, which no other targeting
      -- question here reads. `source` is already the object rule 702.11d names in
      -- both halves: the spell object for a spell, and for an ability the object
      -- CR 113.7 says generated it, which is the permanent this caller passes.
      --
      -- Hoisted like `pcs`, so one slot takes one view rather than one per
      -- candidate; and a THUNK, so a slot with no "hexproof from" candidate on it
      -- -- which is every slot on almost every board -- pays for neither the view
      -- nor the control-grant walk it would force. `grants` arriving as a
      -- parameter does not change that: the wrapper above passes an unforced
      -- Projection.controlGrants, and the enumeration passes one it has already
      -- paid for. That is the same posture opponentOf's controller read takes
      -- below.
      --
      -- A gone source answers from its last known information (CR 113.7a, 608.2b),
      -- at CR 603.3d and at the re-check alike; an id nothing was filed under
      -- answers blank. It answers in the zone it left, so "permanents with corruption
      -- counters" names a dead one (CR 109.2). The scenarios with "gone" in their
      -- names prove each reader this view feeds.
      sourceView = Maybe.fromMaybe (Projection.viewOfObjectGiven pcs grants source gs) (Count.orLastZoned (Projection.fullViewGiven pcs grants gs) gs source)
      -- CR 202.3e / 601.2b: ahead of its X, a spell is asked at every mana value
      -- the X could give it, so a protection reading one refuses only a
      -- recipient no X reaches. The scenario
      -- detonate-is-offered-where-only-its-announced-x-escapes-rebbec proves it.
      sourceViews
        | unannounced,
          kind == StackObjectKind.Spell,
          Maybe.isNothing (Binding.amountOf Binding.variableX (bindings <> foldMap Object.bindings (Game.lookupObject source gs))) =
            PlayerEffect.proposedViews sourceView (aimedQualities pcs gs) source VariableChoice.Announced gs
        | otherwise = [sourceView]
      -- An ability's controller is its own and not its source's (CR 113.8), so
      -- "abilities your opponents control" is asked of `perspective`. The
      -- scenario shielding-plax-lets-your-ability-resolve-once-an-opponent-takes-its-source
      -- proves it. "Abilities from sources your opponents control" reads the same
      -- (docs/decisions/whose-ability-from-sources-your-opponents-control-names.md).
      aimerView = sourceView {Filter.controller = perspective}
      rowsOf pid = Snapshot.playerRowsOf (board pools) pid gs
      -- CR 801.4's range, split from CR 109.5's "you": nobody's for a planar
      -- source (CR 801.18), which hexproof's `perspective` below still reads.
      reach = perspective >>= \you -> Plane.rangePerspective source you gs
      keep recipient =
        not (sourceOnStack && Recipient.objectOf recipient == Just source)
          && Foldable.all (\you -> inRangeGiven grants you recipient gs) reach
          && Foldable.any (\view -> targetable kind pcs rowsOf perspective source view gs recipient) sourceViews
          && not (Foldable.any stopped (Recipient.objectOf recipient))
      -- CR 101.2's printed prohibitions (Parun.Engine.TargetRestriction), asked
      -- of `kind` rather than of `source`: Dense Foliage stops a spell and not
      -- a triggered ability whose source is that spell.
      stopped oid =
        TargetRestriction.stops pcs grants (targetRestrictionRows pools) kind requirements aimerView oid gs
          || bannedByPlayer oid
      -- The same prohibition resolved onto a player rather than printed on a
      -- permanent (Autumn's Veil): the candidate's controller's rows, read
      -- live, so a creature they gained control of later is covered. Hoisted,
      -- and empty on almost every board, so no candidate's controller is read.
      playerBans = filter (not . Foldable.null . snd) (fmap (\pid -> (pid, PlayerEffect.targetingRestrictions (rowsOf pid))) (Game.stillPlaying gs))
      bannedByPlayer oid =
        not (Foldable.null playerBans)
          && Foldable.any
            (\pid -> Foldable.any (\bans -> PlayerEffect.forbidsTargeting bans pid kind aimerView oid gs) (lookup pid playerBans))
            (Projection.controllerOfGiven grants oid gs)
   in filter keep (admittedListGiven reader pools perspective unannounced bindings acquisition source slot gs)

-- CR 801.5a: the recipients @chooser@ may name for an ability of @source@ --
-- those within their own range, which the controller's cut
-- (legalRecipientsGiven) does not reach. Neither range applies to a planar
-- source (CR 801.18, Plane.rangePerspective).
inChooserRange :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Set.Set Recipient.Recipient -> Set.Set Recipient.Recipient
inChooserRange source chooser gs =
  let grants = Projection.controlGrants gs
   in Set.filter (\r -> Foldable.all (\you -> inRangeGiven grants you r gs) (Plane.rangePerspective source chooser gs))

-- CR 801.2: is this recipient within @you@'s range of influence -- a player
-- within range, or an object Projection.objectInRangeGiven admits? CR 801.4 is
-- the reader: legalRecipientsGiven asks it of the controller of the spell or
-- ability, and of nobody for a planar source (Plane.rangePerspective).
inRangeGiven :: [Projection.ControlGrant] -> PlayerId.PlayerId -> Recipient.Recipient -> GameState.GameState -> Bool
inRangeGiven grants you recipient gs = case (Recipient.playerOf recipient, Recipient.objectOf recipient) of
  (Just pid, _) -> Game.inRangeOf you pid gs
  (Nothing, Just oid) -> Projection.objectInRangeGiven grants you oid gs
  (Nothing, Nothing) -> True

-- CR 115.1 / CR 303.4c / CR 701.3a: the recipients the SLOT itself admits -- its
-- Pool's base candidate set (CR 115.4's "any target" is creatures, planeswalkers
-- and battles on the battlefield plus players still in the game) narrowed by its
-- Filter. Rule 702's targeting restrictions are NOT applied.
--
-- Separate from legalRecipients because "can't be the target of" and "is an
-- illegal object to be attached to" are different questions, and rule 702 says so
-- itself: protection states both halves separately (CR 702.16b for targeting, CR
-- 702.16c for attachment), while shroud (CR 702.18) and hexproof (CR 702.11)
-- state only the first -- so an Aura already attached to a permanent that has
-- shroud stays attached, and Attach.attachmentFor may move one onto it.
--
-- Hence the two callers here rather than at legalRecipients:
-- Sba.stillLegalEnchant's general path (CR 303.4c) and Attach.attachmentFor (CR
-- 701.3a). Both ask what the enchant SLOT admits; neither is a player choosing a
-- target.
--
-- No slot bindings, and neither caller can want any: both ask what an ENCHANT
-- slot admits, which CR 702.5a makes the ability's own restriction.
admittedRecipients :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> Set.Set Recipient.Recipient
admittedRecipients perspective source slot gs =
  admittedGiven Nothing (wholePools gs) perspective False Map.empty (Game.acquisitionOf source gs) source slot gs

admittedGiven :: Maybe AbilityName.AbilityName -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> Set.Set Recipient.Recipient
admittedGiven reader pools perspective unannounced bindings acquisition source slot gs =
  Set.fromDistinctAscList (admittedListGiven reader pools perspective unannounced bindings acquisition source slot gs)

-- The same recipients ascending and lazily, legalRecipientListGiven's half.
--
-- A slot whose chooser's seat binding (SlotChooser.slot) the bindings do not
-- hold yet admits the union over every seat that could announce it
-- (chooserSeats): CR 601.2c's offer and every fillability gate ahead of it. askChooser narrows it to the seat that does,
-- and once stampChoosers has bound that seat, CR 608.2b reads it alone.
admittedListGiven :: Maybe AbilityName.AbilityName -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> [Recipient.Recipient]
admittedListGiven reader pools perspective unannounced bindings acquisition source slot gs = case TargetSlot.chooser slot of
  Just (SlotChooser.MkSlotChooser who (Just bound))
    | not (Map.member bound bindings) ->
        let seats = foldMap (\you -> chooserSeats you source bindings (Just who) gs) perspective
            bySeat seat = Set.fromDistinctAscList (admittedOnceGiven reader pools perspective unannounced (Map.insert bound (Binding.toPlayer seat) bindings) acquisition source slot gs)
         in Set.toAscList (foldMap bySeat seats)
  _ -> admittedOnceGiven reader pools perspective unannounced bindings acquisition source slot gs

-- admittedListGiven under one binding environment.
admittedOnceGiven :: Maybe AbilityName.AbilityName -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> GameState.GameState -> [Recipient.Recipient]
admittedOnceGiven reader pools perspective unannounced bindings acquisition source slot gs =
  let Snapshot.MkSnapshot {Snapshot.projected = pcs, Snapshot.grants = grants} = board pools
      pool = TargetSlot.pool slot
      narrowing = TargetSlot.filter slot
      context = slotContext reader perspective unannounced bindings acquisition source (TargetSlot.amount slot) gs
      -- ONE whole-board projection and ONE control-grant walk for the whole
      -- slot: both the base pool's creature test and the Filter's per-candidate
      -- view are asked of every object on the battlefield, and each was a fresh
      -- Projection.gather (#200). The snapshot argument is at
      -- Projection.projectGiven, and holds here because this is a pure function of
      -- one GameState.
      --
      -- `pcs` and `grants` are both the CALLER's thunks so that
      -- legalRecipientsGiven's restriction pass and this admission pass share one
      -- projection and one grant walk rather than taking two of each -- and, one
      -- level further out, so that a whole enumeration shares one of each (#716).
      -- Thunks, so a slot that asks neither question pays for neither.
      viewOf recipient = case recipient of
        -- CR 115.1: a player candidate is narrowed too ("target opponent"), by a
        -- Filter that asks about the player rather than about an object -- the
        -- IsPlayer atom (#168). Every object-shaped atom is vacuously False
        -- against a player view, so a slot that says "target creature you
        -- control" cannot accidentally admit a player.
        --
        -- Through Count.playerView rather than Filter.playerView so that the one
        -- atom CR 120.1 lets a player answer -- was this seat dealt damage this
        -- turn (Needle Drop) -- is read off the board here as it is in the
        -- Scope.OverPlayers fold, rather than going vacuously False.
        Recipient.ToPlayer pid -> Just (Count.playerView gs pid)
        Recipient.ToCreature oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        Recipient.ToPlaneswalker oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        Recipient.ToBattle oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        Recipient.ToObject oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)
        -- Unreachable: no pool holds a pile. CR 406.4's pile is substituted into
        -- the OFFER by piledOffer, after this narrowing has run over the cards
        -- it stands for.
        Recipient.ToPile _ -> Nothing
      offered = do
        recipient <- Set.toAscList (basePoolGiven pools context (Binding.targetsOf bindings) pool gs)
        Just view <- [viewOf recipient]
        pure (recipient, view)
      -- CR 109.5 / 115.1: a PLAYER candidate is judged through
      -- Count.playerMatches, which bakes the board-shaped player atoms
      -- (Controls, CardsInZone, HasLife, ...) against that candidate first --
      -- Keeper of the Beasts' "target opponent who controls more creatures
      -- than you". Every other candidate goes through the arms below.
      isPlayerCandidate (recipient, _) = Maybe.isJust (Recipient.playerOf recipient)
      (players, objects) = List.partition isPlayerCandidate offered
      -- CR 608.2h: a bound object already gone answers IsControllerOfBound as it
      -- last existed, which
      -- data/scenarios/lucy-maclean-copies-a-token-already-gone-but-not-for-its-last-controller.json
      -- proves.
      objectView = Count.orLastKnown (\oid -> Just (Projection.viewOfObjectGiven pcs grants oid gs)) gs
      admitsPlayer f (recipient, _) = Foldable.any (Count.playerMatches objectView context gs f) (Recipient.playerOf recipient)
      -- Back to the offer's ascending order, which the partition broke.
      inOfferOrder kept = let keep = Set.fromList (fmap fst kept) in filter (\(recipient, _) -> Set.member recipient keep) offered
   in fmap fst $ case narrowing of
        Nothing -> offered
        -- CR 601.2c / 608.2b: an OfEachOtherCandidate operand compares against
        -- the rest of what the slot admits (Filter.amongCandidates), before
        -- CR 702's targeting restrictions cut it -- Topple's "greatest power
        -- among creatures on the battlefield" counts a hexproof creature. CR
        -- 801.11's range cut comes first: the spell sees nothing outside its
        -- controller's range, so neither does the comparison.
        Just f
          | Filter.comparesCandidates f ->
              let reach = perspective >>= \you -> Plane.rangePerspective source you gs
               in inOfferOrder (filter (admitsPlayer f) players <> Filter.amongCandidates context snd f (filter (\(recipient, _) -> Foldable.all (\you -> inRangeGiven grants you recipient gs) reach) objects))
          | otherwise -> inOfferOrder (filter (admitsPlayer f) players <> Filter.amongCandidates context snd f objects)

-- THE Filter.Context a target SLOT's own filter is matched against. Extracted
-- from admittedGiven so that CR 608.2h's departed host (lastKnownAdmits below)
-- is judged against the same context a live candidate is, rather than against a
-- bare Filter.contextFor that would answer differently for the atoms filled
-- here.
--
-- THE one site that fills Filter.slotAmount, and one of the two that fill
-- Filter.defendingPlayer, because it is the one site that
-- matches a TARGET SLOT's Filter -- both of CR 115's moments (CR 601.2c's
-- choosing and CR 608.2b's re-check) reach those atoms through here, and CR
-- 702.134a, CR 702.39a, CR 202.3's computed bound and CR 508.5's printed
-- "defending player controls" (Sensational Spider-Man) are the clauses that
-- write them in a slot. CR 508.1c's gate is where the other defending-player
-- read is (Parun.Engine.CombatRestriction.inForce, Armored Galleon), and no
-- target slot can reach it. All are thunks: a slot whose filter never names
-- an atom pays for neither the source's projection, the combat lookup, nor the
-- bound's evaluation.
--
-- `reader` is the name of the ability announcing the slot (Filter.reader, CR
-- 607.5): ActivatedAbility.name at CR 602.2b, TriggeredAbility.name at CR
-- 603.3d, Resolve.Slots.resolvingAbilityName at CR 608.2b and at CR 115.7's
-- re-choice. Nothing for a spell and an enchant slot, each of which reads as
-- the source's own.
-- Every announcement-side entry point takes it first; legalRecipients and the
-- enchant-slot readers (admittedRecipients, stillAdmitted, lastKnownAdmits)
-- pass Nothing.
slotContext :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> Maybe Quantity.Type.Quantity -> GameState.GameState -> Filter.Context
slotContext reader perspective unannounced bindings acquisition source amount gs =
  let -- CR 601.2c's chosen recipients out of the announcement's whole binding
      -- environment, which is what the two slot-reading atoms below want; the
      -- amounts beside them go to boundAmounts instead.
      targets = Binding.targetsOf bindings
      -- Every slot-derived field through Projection.framedBySlots, the filler a
      -- resolution's context goes through too, off the announcement's whole
      -- binding environment: CR 603.2's own bindings for a triggered ability
      -- (Harness the Storm's cast spell), whatever sibling slots the first
      -- pass answered, and any group a reflexive ability captured (CR 603.7c,
      -- Nihiloor's tapped creature, which its scenario "steals from each
      -- opponent" proves).
      --
      -- Sibling slots are how "another target creature" is written (Fall of
      -- the Hammer's Not (IsBound "dealer")): CR 601.2c makes sharing a target
      -- the default, so the restriction is a Filter the card writes. WIDENING
      -- at CR 601.2c is still the offer: legalSetsGiven's first pass hands
      -- every slot the seed alone, so a slot not answered yet has no key, and
      -- selectionLegal is where an announcement naming one creature twice is
      -- rejected.
      --
      -- A departed sibling TARGET answers from last known information: its
      -- controller by Run Away Together's ruling, its creature types by Raise
      -- the Draugr's, and its name by the same reading, CR 608.2b's last
      -- sentence governing the effect rather than this legality check.
      base = Projection.framedBySlots gs (Binding.recipientsBySlot targets bindings) framed
      framed =
        -- CR 607.5: the choices of the abilities `acquisition` names -- the
        -- one a resolving ability froze, at CR 608.2b's re-check.
        (Projection.framedWith (SourceContext.choicesOf acquisition source gs) source gs (Filter.contextIn gs perspective (Just source)))
          { -- Nothing HERE and filled below: CR 202.3's computed bound is the slot's
            -- own Quantity, and evaluating one takes a Filter.Context -- so this
            -- record is the context the evaluation runs in, and the answer is laid
            -- over it. Nothing inside it is what makes that non-circular: no Quantity
            -- arm reads this field.
            Filter.slotAmount = const Nothing,
            -- False HERE and laid over below, slotAmount's reason one field up: the
            -- answer turns on whether that evaluation came back with a number.
            Filter.boundUnannounced = False,
            -- CR 508.5, asked of the SOURCE: rule 702.39a's clause is on an
            -- attacking creature, and `source` is the object CR 113.7 says the
            -- ability came from. A source that never attacked -- Yare, a spell
            -- -- has no creature to resolve it by, so CR 802.2a's controller
            -- chooses one defending player: any of them while the targets are
            -- being chosen (selectionLegal admits one player's alone), and at
            -- CR 608.2b the one the announcement chose (stampDefendingPlayers).
            Filter.defendingPlayers = case Defender.defendingPlayerOf Projection.viewWithLastKnownAnywhere source gs of
              Just defending -> [defending]
              Nothing -> maybe (Defender.designatedPlayers gs) Set.toList (Map.lookup Binding.chosenDefendingPlayers (Binding.slotPlayers bindings)),
            -- Nothing: a target slot is judged before the effect names anyone, so
            -- there is no recipient it could have reached yet. CR 119.5's atom
            -- lives in an effect's QUANTITY, which is evaluated later and
            -- elsewhere.
            Filter.recipient = Nothing,
            -- EMPTY: CR 702.122d's and 702.196b's prohibitions are read where
            -- the keyword's cost picks its candidates
            -- (Parun.Engine.Cost.tapCandidates) and no target slot's Filter
            -- carries the atom, neither cost targeting (CR 115.10a).
            Filter.cantPayKeywordCost = Map.empty,
            -- Empty: CR 205.2a's read of the subject's host is
            -- Parun.Engine.Attach.hostsFor's to fill, and an announcement has no
            -- attach subject at all.
            Filter.subjectHostCardTypes = Set.empty,
            -- CR 603.2's NUMBERS out of the same environment: "that much", the
            -- amount the trigger's own event stamped, which the bound below reads
            -- through Quantity.InSlot. Not an atom's input -- no Filter arm reads
            -- this map -- but the channel Parun.Engine.Quantity needs, CR 603.3d
            -- choosing the target before the ability object holds a binding of its
            -- own. Read at both of CR 115's moments, like every field here.
            Filter.boundAmounts = Map.mapMaybe Binding.Type.amount bindings,
            Filter.slotStickers = Map.mapMaybe Binding.Type.sticker bindings,
            Filter.slotVotes = Map.mapMaybe Binding.Type.votes bindings,
            -- Nothing: a target slot's filter sits in no Quantity, so nothing
            -- aims it at an object.
            Filter.evaluated = Nothing,
            -- Nothing: rule 702.16k's targeting
            -- clause is read where the protection quality is (targetable below),
            -- and a slot's own filter is judged against a candidate rather than
            -- against an aiming object -- so no atom here wants the aimer.
            Filter.aimingController = Nothing,
            -- Empty: CR 123.6's carrier stickers are read off a PROTECTION
            -- quality, and a target slot's filter is none of the four
            -- positions rule 702.16 reads one in.
            -- Parun.FilterPositionLintSpec's position lint is what keeps a card
            -- out of the slot.
            Filter.carrierStickers = Seq.empty,
            -- CR 607.2a's last exiled card is the MANA unit's, never a slot's.
            Filter.sourceLastExiled = Nothing,
            -- CR 607.5: the ability announcing the slot, so an acquired one's
            -- "target card exiled with this" reads its own pair's exiles.
            -- data/scenarios/myr-welder-acquired-dino-dna-copies-only-what-its-pair-exiled.json
            -- is the proof.
            Filter.reader = reader,
            -- CR 106.7, at both of CR 115's moments (Break the Ice).
            Filter.couldProduce = Production.couldProduce gs
          }
      -- Last known information for every object the bound refers to, targeted or
      -- not (Nihiloor's tapped creature; a departed sibling target): the bound
      -- is part of this legality check, which reads a departed sibling's
      -- controller, creature types and name the same way (above), so a number
      -- does too (counted-verdict-counts-a-dead-gauge-from-last-known-information).
      boundView = Projection.viewWithLastKnownAnywhere gs
      evaluated = amount >>= Quantity.evaluate boundView base gs source
      -- CR 109.4: the bound read for a candidate its controller controls,
      -- PlayerRef.Candidate standing for that player (Drown in the Loch's
      -- "its controller's graveyard"); the shared number above for an amount
      -- that never names the candidate.
      evaluatedFor controller = case (amount, controller) of
        (Just quantity, Just pid) ->
          let named = Quantity.forCandidate pid quantity
           in if named /= quantity then Quantity.evaluate boundView base gs source named else evaluated
        _ -> evaluated
   in -- CR 202.3 / 601.2c: the slot's own computed bound, evaluated
      -- against the context above and handed to the Measures atom's
      -- EnclosingAmount operand.
      -- THIS is the one site that fills it, sourceMeasures' and slotNames' sibling
      -- in that respect and for the same reason: the atom lives in a target
      -- slot's Filter, and this is where one is matched -- at both of CR 115's
      -- moments, so the bound is read again at CR 608.2b rather than frozen at
      -- CR 601.2c.
      --
      -- Evaluated against the SOURCE (Celestine's "the amount of life YOU gained
      -- this turn" is CR 109.5's you, which `perspective` above carries), never
      -- against the candidate: the bound is one number for the whole slot, or
      -- one per controller where the amount names PlayerRef.Candidate
      -- (`evaluatedFor`).
      --
      -- A Quantity.InSlot bound belongs to the announcement and not the source
      -- (CR 113.7, 603.2), so `boundAmounts` above carries it: Venerable
      -- Warsinger's "where X is the amount of damage this creature dealt to that
      -- player".
      --
      -- A THUNK for sourceMeasures' reason: a slot naming an amount whose filter
      -- never asks pays for no evaluation.
      base
        { Filter.slotAmount = evaluatedFor,
          -- CR 601.2b: the slot NAMES a bound and the announcement that would fix it
          -- has not been made -- Stir the Grave's "mana value X or less" at the
          -- castability gate, which runs before its caster names X. Only then, so a
          -- bound the announcement DID make and that still cannot be read stays
          -- vacuously False, and a slot naming no bound at all is untouched.
          -- Filter.boundUnannounced carries the rest of the argument.
          Filter.boundUnannounced = unannounced && Maybe.isJust amount && Maybe.isNothing (evaluatedFor perspective),
          -- The same floor for a filter reading X itself (Operand.AmountInSlot)
          -- rather than through the slot's amount.
          Filter.xUnannounced = unannounced && Maybe.isNothing (Binding.amountOf Binding.variableX bindings)
        }

-- CR 608.2h asked of a target SLOT: would it admit `host` as that object MOST
-- RECENTLY existed, once `host` no longer exists at all? The counterpart of
-- admittedGiven above for a departed object, and NOT a widening of it: an
-- enumeration over a pool can only ever offer what a zone holds now, so an
-- object the game has already forgotten has to be asked about by id.
--
-- The one caller is Parun.Engine.Attach.attachableWithLastKnown, which is itself
-- called only from CR 701.3a's search-side question (Auratouched Mage's "an Aura
-- card that could enchant it", with the Mage killed in response to its own
-- trigger). It answers a BOOL rather than a Recipient because there is no live
-- recipient to hand back: nothing will be attached to a host that is gone.
--
-- False when nothing was filed, which is the same no-op every other CR 608.2h
-- reader gives an id it has no record of.
lastKnownAdmits :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> ObjectId.ObjectId -> GameState.GameState -> Bool
lastKnownAdmits perspective source slot host gs =
  let context = slotContext Nothing perspective False Map.empty (Game.acquisitionOf source gs) source (TargetSlot.amount slot) gs
      admits view =
        poolHeldLastKnown (TargetSlot.pool slot) view
          && Maybe.maybe True (Filter.matches context view) (TargetSlot.filter slot)
   in -- lastKnownOf first, so a host that is still on the board falls to False
      -- here rather than being answered off the live view viewWithLastKnownAnywhere
      -- would hand back: that board is attachmentFor's question, not this one.
      Maybe.isJust (Game.lastKnownOf host gs)
        && Maybe.maybe False admits (Projection.viewWithLastKnownAnywhere gs host)

-- Which pools could have held an object that no longer exists, judged from its
-- last known card types. The POOL half of lastKnownAdmits above, and it is not
-- optional: an enchant ability keeps its "creature" in the POOL rather than in
-- the Filter (Unholy Strength's slot is Pool.Creatures with no filter at all),
-- so a last-known check that matched only the filter would let a departed LAND
-- be enchanted by "enchant creature".
--
-- A total case for basePoolGiven's reason: a new Pool constructor must break the
-- build here rather than default to an answer.
--
-- Every battlefield pool reads the last known CARD TYPES, since CR 110.4 makes
-- which objects can be permanents a fact about their types. The record carries no zone
-- of its own, so what is read is what the object WAS rather than where it was;
-- the caller only ever asks about an ability's source, which was a permanent
-- while it existed.
--
-- A REGRESSION FENCE in one direction only. Answering False for every pool
-- reddens Parun.AuraSpec's "the Aura the dead Mage could have hosted is in
-- alice's hand", so the creature test is paid for; answering True for every pool
-- reddens nothing, because the one card that asks this question is a CREATURE
-- and Pool.Creatures is what its Aura's slot names. A card searching for an Aura
-- from a noncreature source would be the observer.
--
-- The other pools answer False. CR 400.7 makes an object that changed zones a
-- new object, so the id this is asked about names nothing in a graveyard, in
-- exile or on the stack -- and Pool.Players is not even asked, its candidates
-- being players, which have no last known information and are looked up by
-- PlayerId rather than by ObjectId.
poolHeldLastKnown :: Pool.Pool -> Filter.View -> Bool
poolHeldLastKnown pool view =
  let types = Filter.cardTypes view
      hasType t = Set.member t types
   in case pool of
        Pool.Creatures -> hasType CardType.Creature
        Pool.Permanents -> Foldable.any Card.isPermanentType (Set.toList types)
        Pool.AnyTarget -> hasType CardType.Creature || hasType CardType.Planeswalker || hasType CardType.Battle
        Pool.SpellsAndPermanents -> Foldable.any Card.isPermanentType (Set.toList types)
        -- Only the planeswalker half can be asked: the player half is looked up by
        -- PlayerId, as Pool.Players below is. A REGRESSION FENCE rather than a
        -- proven behaviour: the one caller asks about an ENCHANT slot, and CR
        -- 702.5d keeps an Aura that can enchant a player off permanents, which
        -- rules this pair out, so answering False here reddens nothing.
        Pool.PlayersAndPlaneswalkers -> hasType CardType.Planeswalker
        -- The permanent half, Pool.Permanents's answer, for the arm above's reason
        -- and, for an exiled partner, CR 400.7's below.
        Pool.PermanentsAnd _ -> Foldable.any Card.isPermanentType (Set.toList types)
        Pool.Players -> False
        Pool.Spells -> False
        Pool.Abilities -> False
        Pool.SpellsAndAbilities -> False
        Pool.CardsInGraveyard _ -> False
        Pool.CardsInExile -> False
        Pool.CardsInAnte -> False
        -- The battlefield half, Pool.Creatures's or Pool.SpellsAndPermanents's
        -- answer; neither card half is a permanent.
        Pool.CardsInGraveyardAnd partner _ -> case partner of
          GraveyardPartner.BattlefieldCreatures -> hasType CardType.Creature
          GraveyardPartner.ExiledCards -> False
          GraveyardPartner.SpellsAndPermanents -> Foldable.any Card.isPermanentType (Set.toList types)

-- CR 702.18a (shroud), CR 702.11b/702.11d (hexproof) and CR 702.16b
-- (protection): THE targeting-restriction gate, the one every restriction rule
-- 702 states lands in. It is asked of a candidate the slot has already admitted,
-- and it answers with CR 101.2's "can't": what it rejects is gone, so no Filter
-- can put it back.
-- Both of CR 115's moments route through legalRecipients, so neither needs a
-- clause of its own here.
--
-- The three restrictions differ in the two things this function reads that
-- Filter.matches does not, which is the whole reason they are separate keywords
-- rather than one keyword with a field:
--
--   * WHO IS AIMING. Shroud names no player, so it stops the permanent's own
--     controller as readily as anyone else, while hexproof's "your opponents
--     control" makes the answer depend on the targeting player. `perspective` is
--     that player -- CR 109.5's "you" -- and CR 702.11b's "your" is the
--     CANDIDATE's controller, which CR 109.5 fixes for a static ability.
--     opponentOf below is that comparison, and both of rule 702.11's permanent
--     clauses carry it. Protection does NOT: rule 702.16b names no player at
--     all, so it stops the candidate's own controller as shroud does.
--   * WHAT IS AIMING. CR 702.11d's variant adds a quality the SOURCE must have
--     -- "[quality] spells your opponents control or abilities your opponents
--     control from [quality] sources" -- which `sourceView` answers and plain
--     hexproof never asks, but for "from activated and triggered abilities",
--     which `kind` answers (`stops` below). Rule 702.16b asks that question of
--     the same view, in the same two halves ("spells with the stated quality" and
--     "abilities from a source with the stated quality"), and asks nothing else.
--
-- The quality is matched against the source with the CANDIDATE's controller as
-- the Context's perspective, not the targeting player's: rule 702.11d's ability,
-- and rule 702.16b's, is a static ability of the candidate, so CR 109.5 fixes its
-- "you" as the candidate's controller, whether or not a printed quality reads a
-- perspective (CR 702.16a: "any characteristic value or information").
--
-- MEMBERSHIP, never the projection's per-keyword count, which CR 702.18b, CR
-- 702.11h and CR 702.16m all say outright. Membership OF EACH KEY rather than of
-- one key, for hexproof and protection alike: the quality rides the constructor,
-- so a permanent's hexproof abilities are however many keys of its keyword map
-- happen to be Hexproof, and CR 702.11h's "the same hexproof ability" is per key.
-- Rule 702.11f's card, which prints two, is exactly the one a single-key lookup
-- would get wrong; CR 702.16g says the same of protection.
--
-- The POST-layer keywords, like every other keyword reader, so a hexproof granted
-- at layer 6 restricts and a Humility'd Slippery Bogle does not -- and, by CR
-- 702.11e, so does a "hexproof from black", which needs no clause of its own here
-- because it is not a separate keyword to strip.
--
-- The battlefield conjunct is CR 113.6. Shroud is printed on a creature card, so
-- a Blurred Mongoose SPELL has none and Cancel may target it. That is
-- load-bearing rather than defensive: Pool.Spells tags a stack object ToObject,
-- and its projection still carries the card's printed keywords. (It also
-- short-circuits `pcs` for a slot whose candidates are all off the battlefield.)
--
-- The restrictions after these three widen this function and nothing else.
--
-- CR 702.18a's "or player" half, CR 702.11c's and CR 702.16b's come in through a
-- DIFFERENT reader. A player has no keywords: rule 702's keywords live on objects
-- and are folded by the CR 613.1-613.7 layers, so the player halves ride the CR
-- 613.10/613.11 player axis: PlayerEffect.CantBeTargetedBy for shroud and
-- hexproof (Ivory Mask, Leyline of Sanctity, Veil of Summer) and
-- PlayerEffect.HasProtectionFrom for rule 702.16b (Runed Halo, The Stasis Coffin).
-- PlayerEffect.protectedFromTargeting and PlayerEffect.protectedFromGiven are
-- the typed questions; this module never sees either constructor, and hands both
-- one gathered row list so that a player candidate is walked once. The two halves are
-- separate readers because they read different things -- post-layer KEYWORDS,
-- which `pcs` holds, versus the CR 613.10/613.11 tier, which the layer machine
-- does not compute at all -- and neither could serve the other.
--
-- NOT because the player half is cheap: PlayerEffect.applying forces
-- Projection.abilityRemoval, a whole-board gather, the moment any permanent
-- carries a player ability. `rowsOf` is the caller's per-player gather of those
-- rows -- Snapshot.playerRows for an enumeration, so the walk is taken once per
-- player rather than once per player candidate per slot.
--
-- EXHAUSTIVE over Recipient rather than routed through Recipient.objectOf: with
-- the player arm split out, an objectOf-shaped match would leave a Nothing branch
-- no input reaches and would silently swallow a new constructor -- a new one must
-- break this build rather than default to targetable.
targetable :: StackObjectKind.StackObjectKind -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> (PlayerId.PlayerId -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]) -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.View -> GameState.GameState -> Recipient.Recipient -> Bool
targetable kind pcs rowsOf perspective source sourceView gs recipient =
  let -- CR 702.11e / 702.18a: the AIMING player's exemptions (Detection Tower,
      -- Autumn Willow), forced only behind a hexproof or shroud ability that
      -- would otherwise stop them.
      exemptions = foldMap (PlayerEffect.hexproofExemptions . rowsOf) perspective
      restrictedObject oid =
        let keywords = Projection.keywordsGiven pcs oid gs
            -- The candidate's controller, read at most once and only where a
            -- hexproof or protection ability is present to ask about it -- every
            -- reader of it sits behind one of those lists being non-empty, which
            -- is no candidate at all on almost every board. See opponentOf.
            controller = Projection.controllerOf oid gs
            hexproofs = Maybe.mapMaybe hexproofQuality (Map.keys keywords)
            -- CR 702.11b's Nothing stops every spell an opponent controls; CR
            -- 702.11d's Just stops only the ones whose source has the quality. CR
            -- 702.11f's card has several of these and is stopped by ANY of them,
            -- that rule making it several abilities rather than one compound one.
            --
            -- "Hexproof from activated and triggered abilities" (Volatile
            -- Stormdrake) names the aiming object and not its source, so IsAbility
            -- answers from `kind` here. `protects` below keeps the source's own
            -- answer: an ability of a coloured spell is from a source with "from
            -- colored spells"' quality (CR 702.16b).
            stops quality = case quality of
              Nothing -> True
              Just f -> Filter.matches (Filter.contextIn gs controller (Just source)) sourceView {Filter.ability = kind /= StackObjectKind.Spell} f
            -- CR 702.16b's qualities, read off the same keys for hexproof's
            -- reason: CR 702.16g makes "protection from [A] and from [B]" two
            -- abilities, so a permanent's protection abilities are however many
            -- keys of its keyword map happen to be Protection, and CR 702.16m's
            -- redundancy is per key.
            --
            -- Rule 702.16b is the SHORTER sentence: it names no player at all,
            -- so this disjunct carries no opponentOf -- a black spell its own
            -- controller casts cannot target their own creature with protection
            -- from black, where hexproof from black would have let it through.
            -- What it asks OF THE SOURCE is `stops (Just f)` above but for
            -- IsAbility, down to the Context: rule 702.16b's ability is the
            -- CANDIDATE's, so CR 109.5 fixes its "you" as the candidate's
            -- controller too.
            --
            -- CR 123.6's carrier stickers are the CANDIDATE's, and so do not go
            -- in `source`: rule 702.16b's quality is matched against the aiming
            -- object, which is what `source` and `sourceView` carry, while the
            -- ability doing the protecting belongs to `oid`.
            --
            -- Rule 702.16k's targeting clause names the controller of the SPELL
            -- OR ABILITY as well as the source object's, so `perspective` --
            -- CR 109.5's "you" for the thing being aimed, which CR 113.8 fixes
            -- as the player who activated it -- goes in beside the quality.
            -- Parun.TargetSpec's "CR 702.16k / 702.16b a Saltfield Recluse the
            -- chosen player steals in response no longer weakens the Nemesis"
            -- proves the source half still answers.
            protects =
              Filter.matches
                (Filter.contextIn gs controller (Just source))
                  { Filter.carrierStickers = Game.stickersOn oid gs,
                    Filter.aimingController = Just perspective
                  }
                sourceView
            -- The conjuncts are in cost order, and the order is the whole reason
            -- `sourceView` costs nothing on an ordinary board: no hexproof or
            -- protection ability at all reads no controller, a hexproof ability
            -- its own controller is aiming past reads no source view, and only
            -- the last conjunct of each forces it. `any` over an empty list is
            -- False without forcing either.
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
        -- readers because the two rules ask different things: shroud and
        -- hexproof narrow by WHO controls the spell (and CR 702.11d's variant by
        -- its source too), and protection by what the SOURCE is alone -- which
        -- is `sourceView` here for the same reason `restrictedObject` reads
        -- `sourceView`, CR 702.16b naming a spell's quality and an ability's
        -- source in one sentence. `perspective` goes
        -- along for rule 702.16k's targeting clause (Filter.aimingController).
        Recipient.ToPlayer pid ->
          let rows = rowsOf pid
           in not (PlayerEffect.protectedFromTargeting rows (PlayerEffect.ignoresPlayerHexproof exemptions) kind perspective source sourceView pid gs)
                && not (PlayerEffect.protectedFromGiven rows (Just perspective) sourceView gs)
        Recipient.ToCreature oid -> restrictedObject oid
        Recipient.ToPlaneswalker oid -> restrictedObject oid
        Recipient.ToBattle oid -> restrictedObject oid
        Recipient.ToObject oid -> restrictedObject oid
        -- Unreachable, for the reason `keep` above gives: no pool holds a pile.
        -- Unrestricted rather than excluded, which is the answer rule 702 gives
        -- every candidate that is not a permanent.
        Recipient.ToPile _ -> True

-- CR 702.11b / CR 702.11d's "your opponents": is `perspective` -- CR 109.5's
-- "you" for the spell or ability being aimed -- someone other than the
-- candidate's controller?
--
-- CR 102.3's every player not on your team, which in a free-for-all (CR 806.1)
-- is every other player -- Parun.Types.Teams.areOpponents, the same predicate
-- Count.playersFor and Filter.matches ask through.
--
-- Takes the controller rather than reading it, because targetable above needs the
-- same answer for CR 702.11d's Context and reading it twice would rebuild the
-- control-grant list twice. That list is Projection.controllerOf's own, not the
-- `grants` legalRecipientsGiven and admittedGiven are handed: it is built only
-- for a candidate that already HAS a hexproof ability, which is no candidate at
-- all on almost every board. Threading `grants` down to here as well is the fix
-- if one ever makes the rebuild matter.
--
-- Nothing either way is False, the vacuous posture every player-referencing
-- question here already takes: a question with no "you" in it names no opponent,
-- and neither does a candidate with no controller -- which CR 110.2 makes
-- unreachable for the battlefield candidates the caller above asks about.
opponentOf :: Teams.Teams -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Bool
opponentOf teams perspective controller = case (perspective, controller) of
  (Just you, Just c) -> Teams.areOpponents teams you c
  _ -> False

-- CR 702.11b / CR 702.11d: the quality one keyword is a hexproof ability from --
-- Nothing for a keyword that is not one at all, `Just Nothing` for rule 702.11b's
-- unqualified ability, and `Just (Just q)` for rule 702.11d's variant. The nested
-- Maybe is the honest shape: the outer answers "is this hexproof?" and the inner
-- carries what rule 702.11d parameterizes.
--
-- Not Projection.hasKeywordGiven's lookup, which asks about ONE key: with the
-- quality on the constructor there is no single key to look up, and rule 702.11f
-- puts two of them on one card.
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
-- shared by every slot of every ability in one enumeration (#1073). One field
-- per Pool constructor that ignores the Filter.Context, which is every one that
-- names no graveyard -- see basePoolGiven for why a graveyard arm cannot be here.
-- Pool.CardsInGraveyardAnd is half of each: its partner is the creature, spell-
-- and-permanent or exile field below, and only its graveyard half is built per slot.
--
-- LAZY FIELDS, and that is the whole design: a record with no strictness
-- annotations makes each pool a thunk, so an enumeration whose abilities all
-- target creatures pays for the creature walk and for nothing else. Sharing it
-- costs a caller that reaches one pool exactly what taking it inline did.
--
-- NOT a Map keyed by Pool. A lookup would want a Nothing arm, and a
-- Map.findWithDefault would let a new Pool constructor slip through silently;
-- basePoolGiven's case is what makes one break the build instead.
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
    -- Not a pool of recipients: the CR 101.2 targeting prohibitions in force,
    -- which legalRecipientsGiven asks of every object candidate, beside the
    -- CR 601.2c requirements it passes over. Lazy, so a
    -- slot that asks none gathers nothing.
    targetRestrictionRows :: [TargetRestriction.Row],
    -- Not a pool of recipients either: the CR 602.5 activation prohibitions in
    -- force (ActivationProhibition.gathered), which the activation gate asks of
    -- every ability. Lazy for targetRestrictionRows' reason.
    activationProhibitionRows :: [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.Type.ActivationProhibition)]
  }

-- The pools of one board.
poolsOf :: Snapshot.Snapshot -> GameState.GameState -> Pools
poolsOf b gs =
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
          -- No onePerObject, unlike anyTargetPool above: the two halves are a player
          -- and an object, so no permanent can appear under two tags here.
          playersAndPlaneswalkersPool =
            Set.union (playerRecipients gs) (planeswalkerRecipientsGiven pcs gs),
          exilePool = exileRecipients gs,
          antePool = anteRecipients gs,
          targetRestrictionRows = TargetRestriction.rows gs,
          activationProhibitionRows = ActivationProhibition.gathered gs
        }

-- The pools of the whole board, projected at once.
wholePools :: GameState.GameState -> Pools
wholePools gs = poolsOf (Snapshot.whole gs) gs

-- The closed part: build the pool's base recipient set over zones, tagging each
-- candidate with how it is referenced (CR 115). Each arm is one field of the
-- caller's Pools and nothing else.
--
-- The Context is the SAME one the Filter is matched against, and the arms that
-- name a GRAVEYARD or EXILE read it -- `bindings` only the graveyard ones: CR
-- 400.1's per-player zones make a pool that names one have to say whose, and a
-- ZoneScope answers with either the Context's perspective (CR 109.5's
-- would-be controller) or another slot's own answer. Every battlefield and stack
-- arm ignores both, because those zones are shared by all players (CR 400.1 again) -- which is what lets those
-- arms be hoisted into Pools and leaves a graveyard one built here, per slot,
-- against that slot's own Context. Exile is shared too and stays hoisted; CR
-- 406.4's per-chooser narrowing is `piledOffer`'s, taken at the prompt rather
-- than here -- see its arm.
basePoolGiven :: Pools -> Filter.Context -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Pool.Pool -> GameState.GameState -> Set.Set Recipient.Recipient
basePoolGiven pools context bindings pool gs =
  let partnerPool partner = case partner of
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
        -- Disjoint halves (CR 113.9), so no object appears under two tags.
        Pool.SpellsAndAbilities -> Set.union (spellPool pools) (abilityPool pools)
        Pool.PlayersAndPlaneswalkers -> playersAndPlaneswalkersPool pools
        -- Disjoint halves (a player, or a card in another zone), so no candidate
        -- appears under two tags.
        Pool.PermanentsAnd partner -> Set.union (permanentPool pools) $ case partner of
          PermanentPartner.Players -> playerPool pools
          PermanentPartner.ExiledCards -> exilePool pools
        Pool.CardsInGraveyard scope -> graveyardRecipients context bindings scope gs
        -- CR 406.1's whole zone, face-down cards included, and hoisted because CR 400.1
        -- shares it between all players the way no graveyard is shared.
        --
        -- CR 406.4's per-chooser narrowing is NOT taken here, and the rule's two halves
        -- are why: a face-down card a player may not look at is still a LEGAL target
        -- for their spell -- the pile they choose instead can name it -- so dropping it
        -- from this set would make CR 608.2b fizzle the very target CR 406.4 handed
        -- them. What the rule restricts is the ANNOUNCEMENT, so `piledOffer` takes the
        -- narrowing where the prompt is raised and nowhere else.
        Pool.CardsInExile -> exilePool pools
        Pool.CardsInAnte -> antePool pools
        -- The graveyard arm above joined to its partner's, built HERE rather than
        -- hoisted into Pools for the graveyard arm's reason: half of it is per-slot.
        -- The partner is the shared thunk, so a slot naming this pool pays the creature,
        -- stack-and-battlefield or exile walk once with every other slot that names one.
        Pool.CardsInGraveyardAnd partner scope ->
          Set.union (partnerPool partner) (graveyardRecipients context bindings scope gs)

-- CR 115.2 (only permanents are legal targets, save for the exceptions the
-- graveyard, exile, spell and player arms above are) with CR 109.2 (an
-- unqualified creature description means a permanent on the battlefield):
-- creatures on the battlefield, per playing player's zone, tagged ToCreature.
-- Reads Projection.isCreatureOf, so a permanent made a creature by the layer
-- system counts and one that lost the type does not.
creatureRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
creatureRecipients gs = creatureRecipientsGiven (Projection.projectAll gs) gs

creatureRecipientsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Set.Set Recipient.Recipient
creatureRecipientsGiven pcs gs =
  let isCreatureId oid = Projection.isCreatureGiven pcs oid gs
   in Set.fromList
        . fmap Recipient.ToCreature
        $ Foldable.concatMap
          (filter isCreatureId . (\pid -> Game.zoneMembers Zone.Battlefield pid gs))
          (Game.stillPlaying gs)

-- CR 115.4 and CR 115.2: planeswalkers on the battlefield, per playing player's
-- zone, tagged ToPlaneswalker -- the planeswalker half of both anyTargetPool and
-- playersAndPlaneswalkersPool. The same walk creatureRecipientsGiven makes and
-- shares its projection with, asking Projection.isPlaneswalkerGiven instead.
--
-- A pool of its own rather than a widened creatureRecipients, because the two
-- describe different candidate sets: CR 306 planeswalkers and CR 302 creatures
-- overlap but neither contains the other, and Pool.Creatures must not start
-- offering planeswalkers. The TAG is not what settles which of CR 120.3's results
-- damage to the candidate has -- Parun.Engine.Projection.damagedCardTypes settles that
-- off the projection when the damage is applied -- so a permanent with both card
-- types is deduplicated to one candidate by onePerObject below rather than
-- appearing once per tag.
planeswalkerRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
planeswalkerRecipients gs = planeswalkerRecipientsGiven (Projection.projectAll gs) gs

planeswalkerRecipientsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Set.Set Recipient.Recipient
planeswalkerRecipientsGiven pcs gs =
  let isPlaneswalkerId oid = Projection.isPlaneswalkerGiven pcs oid gs
   in Set.fromList
        . fmap Recipient.ToPlaneswalker
        $ Foldable.concatMap
          (filter isPlaneswalkerId . (\pid -> Game.zoneMembers Zone.Battlefield pid gs))
          (Game.stillPlaying gs)

-- CR 115.4: battles on the battlefield, per playing player's zone, tagged
-- ToBattle. planeswalkerRecipientsGiven's twin one card type over, sharing the same
-- walk and the same projection, and a pool of its own for the same reason: CR 310
-- battles are a candidate set that neither contains nor is contained by the other
-- two.
--
-- The walk is over each still-playing player's slice of the battlefield, which
-- Game.zoneMembers cuts by OWNER -- the same walk the two arms above make, and the
-- reason it is right here is that CR 115.4 draws no line at all: neither the
-- battle's controller nor its protector narrows the candidates. Being a legal
-- target is not being attackable (CR 310.9b): a "deals 3 damage to any target"
-- spell may name a battle whose protector the caster is.
battleRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
battleRecipients gs = battleRecipientsGiven (Projection.projectAll gs) gs

battleRecipientsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Set.Set Recipient.Recipient
battleRecipientsGiven pcs gs =
  let isBattleId oid = Projection.isBattleGiven pcs oid gs
   in Set.fromList
        . fmap Recipient.ToBattle
        $ Foldable.concatMap
          (filter isBattleId . (\pid -> Game.zoneMembers Zone.Battlefield pid gs))
          (Game.stillPlaying gs)

-- CR 115.4 lists what may be chosen -- "creatures, players, planeswalkers, or
-- battles" -- rather than how many ways there are to choose one, so a PERMANENT
-- with more than one of those card types is one candidate and not one per card
-- type. Liquimetal Coating plus March of the Machines makes Jace Beleren an
-- artifact creature planeswalker (CR 205.1b), and offering him twice would be one
-- target choice too many.
--
-- The survivor keeps the earliest list's tag, and which that is carries no rules
-- weight: Parun.Engine.Projection.damagedCardTypes reads the recipient's PROJECTED
-- card types as the damage is applied, so every one of CR 120.3's results the
-- permanent is owed applies whichever tag it was chosen under. What the fixed
-- order buys is that the answer is deterministic. It can still differ from the
-- tag a target was chosen under, the permanent's types having changed since, so
-- CR 608.2b's re-validation (stillLegalAmong) asks after the object and takes the
-- tag it has now.
--
-- Players are unioned in outside this, because CR 115.1 makes a player a
-- recipient in its own right rather than an object, so no permanent can collide
-- with one.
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

-- CR 112.1 / 112.1a: only spells on the stack, tagged ToObject; abilities
-- and permanents are excluded by Game.isSpell.
spellRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
spellRecipients gs = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Game.isSpell oid gs) (TurnRegisters.stack (GameState.turn gs))))

-- CR 113.9: only activated and triggered abilities (Source.OfAbility /
-- OfTrigger / OfInherentTrigger) on the stack, tagged ToObject; spells and
-- permanents are excluded by Game.isAbility. Stifle's "target activated or
-- triggered ability"; Squelch's "target activated ability" is this same walk
-- narrowed by Filter.IsActivatedAbility, which is the card's own restriction and
-- not the pool's.
--
-- The same walk spellRecipients makes over the same list, and DISJOINT from it by
-- construction, which is CR 113.9's first two sentences.
--
-- Nothing filters out a MANA ability, and nothing needs to: CR 605.3b and CR
-- 605.4a keep one off the stack entirely, so this walk can never see one.
-- Stifle's "(Mana abilities can't be targeted.)" is reminder text for those rules
-- -- see Parun.Types.Pool.Abilities.
abilityRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
abilityRecipients gs = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Game.isAbility oid gs) (TurnRegisters.stack (GameState.turn gs))))

-- CR 404.1: the cards in the graveyards the scope names, tagged ToObject -- Raise
-- Dead's "target creature card in your graveyard", and Withered Wretch's "exile
-- target card from a graveyard", which names no player at all. CR 115.2's clause
-- (a), its OTHER-ZONE half, since playerRecipients above is already the "or a
-- player" one.
--
-- ToObject, like permanentRecipients and unlike creatureRecipients, because the
-- candidates are CARDS: CR 109.2's battlefield default is switched off by the
-- card's own word "card", so "creature" is a Filter over an untagged card here.
-- Game.zoneMembers Zone.Graveyard is per-OWNER (CR 400.3), which is what makes
-- the scope answerable at all -- CR 108.4 gives a card in a graveyard no
-- controller to ask about.
--
-- Whose graveyard is the ZoneScope's answer, read by zoneScopePlayers
-- below, in two readings:
--
--   * Scoped is PlayerEffect.playersInScope's, rather than a second reading of
--     CR 109.5 written here: that function folds the one membership test, which
--     is where PlayerScope.Related Opponent's CR 102.3 argument lives. Nothing -> no
--     players is its report of an absent perspective -- the vacuous posture every
--     player-referencing Filter atom takes. PlayerScope.Related AnyPlayer never reaches
--     it: "a graveyard" names the whole table with no perspective to lack.
--
--   * InSlot is the PLAYER recipients another slot of the same announcement
--     holds -- Dwell on the Past's "their graveyard". Deliberately the same
--     lookup at both of CR 115's moments, and the moments differ only in what
--     the caller passes:
--
--       - CR 601.2c's one announcement states no order among targets, so
--         nothing has been announced yet and legalSets passes the named slot's
--         own LEGAL SET. The union over it is every card the announcement could
--         reach -- a superset of any one coherent answer, which selectionLegal
--         then judges whole. No order between the two slots is invented, which
--         is what a one-slot-at-a-time prompt would have to do. The SET stays
--         the union; it is the COUNT that slotCapacities narrows to one
--         coherent answer.
--       - CR 608.2b re-checks a spell whose slots are FILLED, so Resolve passes
--         the chosen targets and the union is over the one player named.
--
--     A slot holding an object rather than a player contributes nothing, the
--     same empty answer ObjectRef gives for a slot holding a player. A slot that
--     is itself InSlot-scoped is answerable but not usefully so: legalSets fills
--     `bindings` from a pass that gave it no bindings of its own, so it holds
--     nothing and this is empty -- which terminates rather than recurring.
--
--   * ControllerOfBound is the arm above's read turned CR 108.4's way -- Hour of
--     Glory's "its controller" -- and the one arm that needs the GameState: the
--     slot holds an OBJECT, which the arm above passes over, and whose it is
--     comes from Projection.controllerWithLastKnown, so CR 608.2h answers for a
--     permanent the same resolution has already moved. Folded over the whole set
--     for the arm above's reason, so CR 601.2c's not-yet-announced moment gets
--     the superset and CR 608.2b's re-check the one object. With a blocker
--     slot it reads the controller as of the last block instead
--     (Count.controllerWhenLastBlockedBy).
graveyardRecipients :: Filter.Context -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ZoneScope.ZoneScope -> GameState.GameState -> Set.Set Recipient.Recipient
graveyardRecipients context bindings scope gs =
  graveyardsOf (zoneScopePlayers (Count.reachOf context gs) (Filter.perspective context) bindings scope gs) gs

-- The players a ZoneScope names, and the WHOLE of what any reading of
-- that type means: the arms are exactly the paragraphs above, and this is
-- the one place they are read.
--
-- Shared with Parun.Engine.Resolve, whose ObjectRef.EachCardInGraveyard sweep asks
-- the same question at CR 608.2c; see #1310. The two callers differ only in what
-- they do with the answer -- a target pool wants CR 404.1's cards as recipients,
-- a sweep wants them filtered -- so splitting here rather than at the
-- recipients keeps one reading of the scope for both.
--
-- Every arm is cut to @reach@'s Players.table, CR 801.4 for a target pool and
-- CR 801.10 at resolution; Scoped's playersInScope has already cut. @reach@ is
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

-- CR 404.1 over a list of players, deduplicated by the Set the caller gets back.
graveyardsOf :: [PlayerId.PlayerId] -> GameState.GameState -> Set.Set Recipient.Recipient
graveyardsOf pids gs =
  Set.fromList
    . fmap Recipient.ToObject
    $ Foldable.concatMap (\pid -> Game.cardsIn Zone.Graveyard pid gs) pids

-- CR 406.1: the cards in the exile zone, tagged ToObject -- Riftsweeper's
-- "choose target face-up exiled card". CR 115.2's clause (a) again, the same
-- other-zone half graveyardRecipients above is, and the second pool to leave the
-- battlefield and the stack behind.
--
-- Reads every card in exile (CR 109.2a), exactly as permanentRecipients reads
-- GameState.battlefield, and takes no scope at all. That is CR 400.1's second
-- sentence: the other zones are shared by all players, so there is no per-player
-- copy of exile to fold over and no "whose" for the Context's perspective to
-- answer -- see Parun.Types.Pool.CardsInExile for why a PlayerScope here would be
-- an owner filter wearing a zone's type.
--
-- No stillPlaying filter, and none is needed -- unlike graveyardRecipients, which
-- folds a list of players and so must have one. CR 800.4a takes every object a
-- departing player owned out of the game, which
-- Parun.Engine.Departure.objectsLeaveWith performs by deleting those ids from
-- every zone, exile included. That sweep is gated on
-- Departure.continuesAfterDeparture, so a two-player loser's exiled cards do stay
-- in the set -- unobservably, because CR 104.2a ends that game at once. The
-- rule's LAST clause pushes the other way and is honoured by the same absence:
-- objects still controlled by that player are exiled, and they are owned by
-- somebody still here.
--
-- EVERY exiled card, face up or face down. CR 406.4's per-chooser substitution
-- is `piledOffer`'s, made as a prompt is raised: that rule asks whether a PLAYER
-- is allowed to look at the card, and this function has no player to ask it of
-- -- which is the same reason this pool takes no scope. Hoisting a per-chooser
-- question in here would answer for whoever the first slot of the enumeration
-- happened to belong to.
exileRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
exileRecipients gs = Set.fromList (fmap Recipient.ToObject (Game.cardsInExile gs))

-- CR 407: the cards in the ante zone, tagged ToObject -- Darkpact's "target
-- card in the ante". exileRecipients' read for its reason: a shared zone (CR
-- 400.1), and public (CR 400.2), so no CR 406.4 pile narrows it.
anteRecipients :: GameState.GameState -> Set.Set Recipient.Recipient
anteRecipients gs = Set.fromList (fmap Recipient.ToObject (Set.toList (GameState.ante gs)))

-- CR 608.2b: a target that left the zone it was chosen in is illegal (its id
-- names an object that no longer exists, per CR 400.7), and legality is
-- otherwise re-judged against the slot in the current state.
--
-- `bindings` is the resolving object's OWN chosen targets, which is what makes
-- CR 608.2b exact where CR 601.2c could only be a superset: a
-- ZoneScope.InSlot pool re-derived here reads the one player the spell
-- actually named, so a card that has since moved to somebody else's graveyard is
-- no longer a legal target for it.
-- Judged by object: CR 115.4 lists what may be chosen and records no kind, so a
-- permanent that was targeted as a planeswalker and is a creature now is the
-- same target. It comes back under the tag it has NOW, which is what CR 120.3
-- reads of it. The scenarios
-- cr-608-2b-any-target-stays-legal-when-a-planeswalker-becomes-a-creature and
-- cr-608-2b-any-target-stays-legal-when-a-creature-becomes-a-planeswalker-again
-- prove both.
stillLegalAlone :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient -> GameState.GameState -> Set.Set Recipient.Recipient
stillLegalAlone kind reader requirements perspective bindings acquisition source slot recipients gs =
  let named = Set.map Recipient.referent recipients
   in if Set.null named then Set.empty else Set.filter (\recipient -> Set.member (Recipient.referent recipient) named) (legalRecipientsGiven kind reader requirements (wholePools gs) perspective False bindings acquisition source slot gs)

-- CR 608.2b over one slot's targets: each judged alone (stillLegalAlone), then the
-- survivors together against the slot's `total`, which refuses them all
-- (Reunion of the House's ruling, "the entire selection of targets is
-- illegal"), and its `together` in the same posture (togetherRefused), as
-- V.A.T.S.'s ruling (2024-03-08) has it: the scenarios named for V.A.T.S. and
-- Rivals' Duel prove it. Both are over the targets still legal alone
-- (docs/decisions/a-capped-target-set-is-re-totalled-over-its-legal-targets.md,
-- docs/decisions/whether-an-illegal-target-counts-among-targets-with-different-controllers.md).
-- data/scenarios/target's Cytoshape cases prove both. Totalling every recipient
-- instead reddens only the hexproof one: a departed target's object is gone (CR
-- 400.7) and weighs nothing.
stillLegalAmong :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Acquisition.Acquisition -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient -> GameState.GameState -> Set.Set Recipient.Recipient
stillLegalAmong kind reader requirements perspective bindings acquisition source slot recipients gs =
  let alone = stillLegalAlone kind reader requirements perspective bindings acquisition source slot recipients gs
   in Set.difference alone (Set.union (togetherRefused acquisition source slot alone gs) (totalRefused (countingBy reader perspective bindings source gs) slot alone gs))

-- CR 303.4c: is `recipient` still one the slot ADMITS -- the same membership
-- question stillLegalAlone asks, minus rule 702's targeting restrictions. See
-- admittedRecipients for why an attached Aura is not asked a targeting question.
--
-- Takes the Pools the CALLER has already built, where stillLegalAlone above takes its
-- own, and has no wrapper that builds them because its only caller,
-- Parun.Engine.Sba.stillLegalEnchant's CR 704.3 pre-pass, has them in hand.
-- Letting this rebuild them was one fresh gather
-- per filtered Aura per state-based-action pass; see #430. It changes no answer, for
-- the reason at Projection.projectGiven: caller and callee are pure functions of
-- the same GameState.
stillAdmitted :: Pools -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Recipient.Recipient -> TargetSlot.TargetSlot -> GameState.GameState -> Bool
stillAdmitted pools perspective source recipient slot gs =
  Set.member recipient (admittedGiven Nothing pools perspective False Map.empty (Game.acquisitionOf source gs) source slot gs)

-- CR 601.2c's announcements a payability gate still has to consider, as the slot
-- maps each would bind: every way of filling every slot of the map handed in,
-- which holds one slot's WHOLE legal set per slot (legalSets), at every count
-- `ranges` (aimingRanges) admits for it. A gate asked before the announcement
-- exists is an EXISTENCE question over these -- CR 601.2 makes a casting legal
-- when the player can comply with every step, not when they can comply blind.
--
-- Every SUBSET of a slot's legal set whose size the range admits, so a slot
-- taking two binds two, and an "up to" slot binds none as one of its answers:
-- Urgent Necropsy, cast with nothing targeted, owes no evidence at all.
-- Parun.CostSpec's "Urgent Necropsy" group proves the empty answer. A
-- subset left empty is omitted from the map rather than bound to the empty set,
-- which is what a slot with nothing to bind has always been.
--
-- Exponential in a plural slot's legal set; aimingsBy is the bounded search a
-- gate takes wherever it can say which targets are interchangeable.
--
-- Over whatever a slot binds: Activatable's maps hold objects, and
-- Parun.Engine.Cast.castAimable's whole recipients, so a player target counts
-- for a per-target cost change.
aimings :: (Ord a) => Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map SlotName.SlotName (Set.Set a) -> [Map.Map SlotName.SlotName (Set.Set a)]
aimings = aimingsBy id id

-- `aimings` up to interchangeable targets: `referent` names what a slot's member
-- IS (a creature and the same object as a permanent are one target, CR 601.2c's
-- "each become a target"), and two referents with one `signature` and the same
-- slots they are legal for are told apart by nothing the caller reads
-- (Parun.Engine.Cost.aimingSignature). So one aiming per way of drawing COUNTS
-- from each such class stands for all of them.
--
-- Per class, each slot draws some number of its members, and the slots' draws may
-- share members (CR 115.3: one object may answer two instances of "target"), so
-- the distinct members a class contributes range from the largest draw to the
-- smaller of the draws' sum and the class's size. Every such number is
-- realised: the first that-many members, dealt to the slots round the class in
-- turn, which covers them all and repeats none within a slot.
--
-- Polynomial in the slots' legal sets for a fixed number of classes -- one class
-- of twenty permanents under Hinata, Dawn-Crowned is twenty-one aimings, where
-- every subset was a million. Parun.CostSpec's "Clever Concealment" group is the
-- board that would not finish.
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
-- narrowed map needs no joint check for the pool's sake: Drafna's Restoration
-- is walked once per player, over that player's graveyard.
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
-- holding none), so every aiming walked shares it. The scenario
-- cr-601-2f-under-hinata-v-a-t-s-on-two-swamps-is-offered-with-a-toughness-shared--control
-- proves it.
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

-- What a recipient IS (Parun.Engine.Cost.aimedReferent): one object answering
-- under two tags is one candidate.
aimedAt :: Recipient.Recipient -> Recipient.Recipient
aimedAt a = maybe a Recipient.ToObject (Recipient.objectOf a)

-- CR 601.2c: this aiming with each `matched` slot (matchedSlots) refilled
-- from its candidates by as many of each class (`classOf`, the walk's
-- signature of a referent) as the walk drew, no two sharing a value on its
-- axis, or Nothing where no such refill exists. The walk classes a matched
-- slot's members without the values they share, so its draws are the counts
-- per class, and the refill is the one aiming at those counts the joint check
-- can accept (pickApart). Parun.CostSpec's "Behold the Sinister Six!" group
-- proves it.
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
-- the same slots changes no slot's verdict in jointlyIllegalGiven:
--
--   * an exclusion reads only membership, which aimingsBy settles exactly
--     between two slots it deals next to each other, in name order, so a
--     recipient also held by a slot named between the two is `crowded`;
--   * a membersGauge bound reads how many of its gauge's members its count's
--     filter keeps, so a gauge member is classed by its own count (`valueOf`
--     with it alone bound), and the reader's members by their legality
--     (`legalUnder`) at every value the gauge could give it;
--   * a `together` reads each member's zone or its subtypes of the family,
--     and a `total` each member's weight;
--   * a Differing `together` reads only the values a member shares with
--     another candidate: a value no other holds collides with nothing, so the
--     distinctly named members of a "different names" slot are one class. A
--     `matched` slot's (matchedSlots) are read not at all, apartAiming
--     choosing them after the walk;
--   * a Sharing `together` is read not at all, sharingSplits having narrowed
--     the slot to members holding one value.
--
-- Parun.CostSpec's "Synthetic Wide Verdict", "Behold the Sinister Six!" and
-- "Scout for Survivors" groups and the scenario
-- cr-601-2f-under-hinata-an-excluded-slot-too-wide-to-walk-is-priced-on-3-forests--control
-- prove the gauge, the exclusion, the Differing values and the weights.
jointSignature :: GameState.GameState -> (TargetSlot.TargetSlot -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Integer) -> (Map.Map SlotName.SlotName Binding.Type.Binding -> TargetSlot.TargetSlot -> Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Recipient.Recipient -> Either Recipient.Recipient (Maybe (Zone.Zone, Maybe PlayerId.PlayerId), [Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))], [Set.Set Subtype.Subtype], [Integer], [Maybe Integer], [Bool])
jointSignature gs valueOf legalUnder apart matched slots sets =
  let declared = Map.keysSet slots
      referent = aimedAt
      gauges = do
        (reader, slot) <- Map.toList slots
        Just (gauge, _) <- [membersGauge declared slots slot]
        pure (reader, slot, gauge)
      -- Each reader's legal referents at every value its gauge could give it,
      -- built once for every recipient.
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

-- CR 601.2c: the counts each slot may be answered with, narrowed by its legal set
-- exactly as chooseTargets narrows the offer (announcedRange, slotCapacities) --
-- what `aimings` above enumerates.
--
-- `announced` is CR 601.2b's X, or Nothing for a map measured before the
-- announcement (`unannounced` in legalSetsGiven): a slot whose count reads the X
-- then admits every count, since the announcement could still make any of them.
aimingRanges :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural)
aimingRanges reader perspective source announced slots sets gs =
  let counting = countingBy reader perspective (Binding.fromChoices Map.empty announced Seq.empty) source gs
   in Map.intersectionWith (announcedRange counting announced) slots (slotCapacities counting announced slots sets gs)

-- CR 115.5 for an object re-aimed while it is on the stack: legalSets' sets,
-- judged from an ability's source permanent, less every recipient naming
-- @self@, the object on the stack. legalRecipients' gate cannot see it there.
-- Parun.TargetSpec's "CR 115.5 Grip of Chaos never redraws the Guildmage's
-- ability onto itself" proves it on CR 115.7's re-aim; CR 707.10c's copy
-- re-aim (Resolve.Common.chooseNewTargetsFor) is a regression fence.
withoutItself :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
withoutItself self = fmap (Set.filter (\recipient -> Recipient.objectOf recipient /= Just self))

-- One legal set per named slot; casting prompts with exactly this map. `source`
-- is the object the targeting is relative to -- the spell object at cast, the
-- source permanent for an ability. The printed "another" needs no separate
-- pass: a slot that excludes its source says so with Not IsSource, and a slot
-- that does not is untouched, so Prodigal Sorcerer may still target itself with
-- AnyTarget (CR 115.4). CR 115.5's self-exclusion is
-- a DIFFERENT rule: unconditional, and firing only where its own words do, for a
-- source that is itself on the stack -- see legalRecipients.
--
-- `seed` is what the announcement ALREADY has bound before any target is chosen
-- -- CR 601.2b's announced X for a cast (Stir the Grave's bound), CR 603.2's
-- trigger bindings for a triggered ability being placed (Harness the Storm's cast
-- spell, Venerable Warsinger's event amount), CR 707.10's copied decisions minus
-- the targets CR 707.10c is re-choosing (Resolve.chooseNewTargetsFor), and CR
-- 602.2b's announced X for an activation (Blighted Nightmare's bound). It joins
-- the per-slot bindings the two passes below build, so an atom that reads a slot
-- cannot tell the two apart.
--
-- `unannounced` is legalSetsGiven's own, forwarded: False at CR 601.2c and CR
-- 608.2b, where the announcement is made and answers a computed bound, and True
-- only for a caller looking ahead of it -- Parun.Engine.Activate's pre-X map and
-- Parun.Engine.Cast.castAimable, each measured before the ChooseX it feeds.
legalSets :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
legalSets kind reader requirements perspective unannounced seed source slots gs =
  legalSetsGiven kind reader requirements (wholePools gs) perspective unannounced seed source slots gs

-- The same map on a board the caller already walked -- see legalRecipientsGiven.
--
-- TWO PASSES, because a card may make one slot's legal set depend on another's:
-- a ZoneScope.InSlot pool names a slot, and so may a CR 202.3 computed bound or
-- a filter, so the first pass answers every slot with no bindings at all and the
-- second re-answers only the slots that name one (secondPass, filterNamesSibling),
-- against the first pass.
-- CR 601.2c states no order among targets, so there is none to consult -- what
-- a dependent slot is offered is the UNION over the answers the slot it names
-- could still take, and selectionLegal is where the announcement is judged as one
-- act.
--
-- The second pass reads the FIRST pass's map and not its own, which is what
-- makes a chain of dependent slots terminate rather than recur: a slot naming
-- another dependent slot reads that slot's first-pass answer, which is empty.
-- No card writes one, and nothing here would loop if one did.
--
-- Ordinary cards pay nothing: `dependent` is empty for every slot map secondPass
-- reports nothing for, so the second pass is a Map.filter over a map with at
-- most a handful of keys. A slot whose FILTER names a sibling ("another") pays
-- one more answer. A slot whose BOUND names a sibling pays one bound
-- evaluation per announcement that sibling could make, up to subsetBudget, and
-- one answer per distinct value (`rebound` below).
legalSetsGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
legalSetsGiven kind reader requirements pools perspective unannounced seed source slots gs =
  let answer bindings slot = legalRecipientsGiven kind reader requirements pools perspective unannounced bindings (Game.acquisitionFor reader source gs) source slot gs
      -- The FIRST pass sees the seed alone, which is the only thing bound before
      -- CR 601.2c chooses anything; the second sees it under the first pass's
      -- answers. Map.union is left-biased, so a target slot's own answer wins over
      -- a seed entry that happened to share its name.
      independent = fmap (answer seed) slots
      widened = Map.union (fmap Binding.toRecipients independent) seed
      declared = Map.keysSet slots
      counting = countingBy reader perspective seed source gs
      -- CR 601.2b's X, where the announcement has made it: the seed's, and the
      -- zero an announcement naming none means (SlotCount.at) -- unknown only to
      -- a caller looking ahead of it.
      announcedX = if unannounced then Binding.amountOf Binding.variableX seed else Just (Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX seed))
      -- A bound naming a sibling is answered once per way ONE announcement could
      -- bind each sibling it names (CR 601.2c): every subset of the sibling's
      -- candidates at every size its count allows, so a fold under an equality
      -- atom finds the one size that admits a candidate (Synthetic Counted
      -- Verdict), and a read of one object (Quantity.AgainstSlot, through
      -- Binding.onlyOne) is answered off each candidate alone (Spawnbroker).
      --
      -- Where a sibling's count has no finite ceiling here -- "any number", or CR
      -- 601.2b's X before it is announced -- or its subsets outnumber
      -- subsetBudget, a bare Members bound is answered from the values it can
      -- reach (membersBoundValues), and any other bound is left OPEN (openBound)
      -- and narrows nothing. selectionLegal's joint check judges the announcement
      -- exactly either way.
      rebound slot =
        let siblings = boundSiblings declared slot
            -- Where the slot's pool and filter read none of those siblings, its
            -- answer turns on the binding only through the bound's VALUE, so one
            -- answer per distinct value is the whole union: the subsets are many on
            -- a wide board, the values few.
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
              Nothing -> legalRecipientsGiven kind reader requirements pools perspective True (Map.delete openSlot widened) (Game.acquisitionFor reader source gs) source slot {TargetSlot.amount = fmap (const openBound) (TargetSlot.amount slot)} gs
      dependent = fmap rebound (Map.filter (secondPass declared) slots)
      -- A FILTER naming a sibling, answered against every candidate the sibling
      -- could take at once and joined to the first pass: Glyph of Delusion's
      -- "target creature that target Wall blocked" reads the Wall positively, so
      -- the seed alone admits nothing, while "another" reads it negatively, so the
      -- seed alone is already the wider answer. The joint check narrows either.
      -- data/scenarios/glyph-of-delusion/ proves the positive read.
      filtered = Map.mapWithKey (\name slot -> Set.union (Map.findWithDefault Set.empty name independent) (answer widened slot)) (Map.filter (filterNamesSibling declared) slots)
   in -- Map.unions is left-biased, so the second pass wins wherever it answered.
      Map.unions [dependent, filtered, independent]

-- Every way ONE announcement could bind these siblings (CR 601.2c): each
-- sibling's candidates in `sets`, every subset at every size finiteRange allows
-- it. Nothing where any sibling's sizes are not finite there. legalSetsGiven's
-- `rebound` and siblingCountOffered both enumerate through here.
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
-- or where the subsets of those sizes outnumber subsetBudget, which is
-- legalSetsGiven's cue to answer the bound without enumerating it.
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

-- Every value a bare CR 202.3 `Members` bound over ONE sibling slot (the
-- gauge) can take across the announcements the gauge could make, or Nothing
-- where the slot is not that shape. Members is additive over the gauge's
-- members, so of n candidates m of which the count's filter keeps, a gauge
-- announced at sizes lo to hi (hi capped by CR 601.2d's division) reaches
-- exactly the integers from lo less the n - m non-matches up to hi capped at m:
-- an interval, answered from ONE evaluation over every candidate (m) and
-- without visiting any subset.
--
-- Additive only where nothing but the gauge's membership moves the value, so the
-- count's filter and the slot's pool, filter, count and division read no slot
-- of the announcement, and neither does the gauge; any other shape is left to
-- the subset search. `valueOf` evaluates the slot's bound under bindings, and
-- `base` is what the gauge is added to: the seed, and in the offer the first
-- pass's answers. Parun.TargetSpec's "CR 601.2c past the subset budget the
-- sibling-count bound is answered exactly" and "CR 601.2d a divided gauge's
-- bound stops at the division" prove it.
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
-- before leaving the bound open ("up to three" over seventeen candidates is 834,
-- and "up to two" over forty-four is 991), and how many announcements
-- jointlyFillableGiven visits before answering fillable ("any number" over ten
-- candidates is 1024), and how many aimings Parun.Engine.Cast.castAimable walks
-- before its gate answers payable.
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

-- n choose k, the size of subsetsOfSize's answer.
choose :: Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural
choose n k
  | k > n = 0
  | otherwise = div (Foldable.product [n - k + 1 .. n]) (Foldable.product [1 .. k])

-- Which slots the second pass re-answers. The POOL's dependency is one half; the
-- CR 202.3 computed BOUND's is the other, and it is here for the pool's reason
-- rather than for jointlyJudged's: against the seed alone a bound naming a
-- sibling slot measures nothing at all -- CR 400.7j's fold over an unbound slot
-- is 0, and a read that insists on one object (Binding.onlyOne) is unanswerable
-- -- so an EnclosingAmount comparison narrows to the mana value 0 candidates or
-- to none,
-- and the first pass would offer such a slot an empty set. Re-answering it
-- against every announcement the named slot could make (legalSetsGiven's
-- `rebound`) is the widening every other dependent slot gets, and
-- jointlyJudged below is where the announcement is narrowed back.
--
-- The FILTER's dependency is not here: legalSetsGiven's `filtered` widens it
-- once, against the union, rather than once per sibling announcement.
secondPass :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
secondPass declared slot =
  dependsOnSlot (TargetSlot.pool slot)
    || boundNamesSibling declared slot

-- Does this slot's FILTER read one of the announcement's own slots?
filterNamesSibling :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
filterNamesSibling declared slot = not (Set.disjoint declared (foldMap BoundSlots.boundSlots (TargetSlot.filter slot)))

-- Does this slot's CR 202.3 computed bound read one of the announcement's OWN
-- slots? The Bool half of boundSiblings below, and the whole of it -- the gates
-- want the Bool, jointlyFillableGiven's search wants the names.
boundNamesSibling :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
boundNamesSibling declared = not . Set.null . boundSiblings declared

-- WHICH of the announcement's slots this slot's bound reads. QuantitySlot.allSlots
-- is the reading half of the rename CR 700.2d applies to the same field
-- (Parun.Engine.Modal.instanceScope), so a bound this reports is a bound that
-- follows its mode's occurrence. The count's reads stay out: the joint check
-- judges which recipients, never how many, and siblingCountOffered and
-- selectionAdmitted judge a count reading a sibling.
boundSiblings :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
boundSiblings declared slot =
  Set.intersection declared (foldMap QuantitySlot.allSlots (Maybe.maybeToList (TargetSlot.amount slot) <> Maybe.maybeToList (TargetSlot.divided slot)))

-- CR 601.2c: a slot's count as offered before the siblings it reads are
-- chosen (Reap's "up to X ... where X is the number of black permanents target
-- opponent controls"): Printed, spanning every value the count takes over the
-- announcements those siblings could make, so the offer reads no sibling.
-- Unchanged for a count reading none, and "any number" where those
-- announcements have no finite size or outnumber subsetBudget. selectionAdmitted
-- judges the count the chosen siblings give, so an announced number no
-- sibling choice backs is reversed (CR 601.2e). Proved by
-- data/scenarios/reap-counts-the-black-permanents-its-target-opponent-controls.json.
--
-- Unprinted: a sibling-counted slot whose count another slot's count reads, in a
-- chain or a loop. Each sibling is enumerated at its count under the seed alone,
-- so the reader is offered too little. Parun.AbilitySlotLintSpec's "no card
-- writes a chained sibling count" keeps it out of card data; the printed card
-- that writes one deletes that lint and enumerates the chain.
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

-- Must this slot's answer be judged against what its SIBLING slots were answered
-- with (CR 601.2c)? Three ways one slot depends on another, and they are the
-- pool's, the filter's and the bound's:
--
--   * the POOL names a slot (dependsOnSlot below), which is Dwell on the Past's
--     "their graveyard";
--   * the FILTER reads one, which is a printed "another" between two slots of
--     one announcement, overriding CR 601.2c's default -- Fall of the Hammer's
--     Not (IsBound "dealer");
--   * the CR 202.3 computed BOUND names one (boundNamesSibling above).
--
-- A fourth reads no sibling but the slot's OWN other targets: TargetSlot's
-- `together`, Decompose's "from a single graveyard" and Behold the Sinister
-- Six!'s "with different names" (togetherRefused), and its `total`, Fire Lord
-- Sozin's "with total mana value X or less" (totalRefused).
--
-- BoundSlots.boundSlots is the read half, the same set Parun.Engine.Resolve's dataflow
-- lint folds over a mode's slots, so an atom that function does not report is one
-- this gate does not fire for -- which is the pairing that comment insists on.
--
-- `declared` is the ANNOUNCEMENT's own slot names, and a filter naming anything
-- else is deliberately not a sibling read: CR 603.2's trigger bindings reach
-- legalSetsGiven and the joint check as `seed` and are never `declared`, so
-- re-deriving such a slot against `chosen` alone would answer it off an empty
-- binding rather than off the trigger's, and reject an announcement the rule
-- allows. Harness the Storm's twin slot is the shape (its filter names
-- `thatSpell`), and that half is a REGRESSION FENCE rather than a proven
-- behaviour: every card in the pool whose slot filter names a seed is on a
-- triggered ability, whose announcement is re-derived under the trigger's own
-- bindings either way, so dropping `declared` reddens nothing.
--
-- legalSetsGiven's offer is a WIDENING of all three -- the union over what a
-- named slot could still take -- so this is where the announcement narrows it.
jointlyJudged :: Set.Set SlotName.SlotName -> TargetSlot.TargetSlot -> Bool
jointlyJudged declared slot =
  dependsOnSlot (TargetSlot.pool slot)
    || filterNamesSibling declared slot
    -- The third read of a sibling slot, beside the pool's and the filter's: CR
    -- 202.3's computed bound. legalSetsGiven's second pass answers such a slot
    -- against the UNION of what the named slot could take, which for a bound is a
    -- widening -- so this is where the announcement's own choice narrows it back.
    || boundNamesSibling declared slot
    || Maybe.isJust (TargetSlot.together slot)
    || Maybe.isJust (TargetSlot.total slot)

-- Does this pool's candidate set depend on what another target slot is answered
-- with (CR 601.2c)? A ZoneScope's InSlot is the one axis that does, wherever
-- it appears; every other pool draws from a zone no slot names.
dependsOnSlot :: Pool.Pool -> Bool
dependsOnSlot = Maybe.isJust . scopeSlot

-- WHICH slot that is, and the whole of dependsOnSlot above: a pool whose
-- candidates are scoped to another slot's answer names it here, and every other
-- pool answers Nothing. Two readers, and they want the two halves -- the gates
-- want the Bool, slotCapacities below wants the name.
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
  -- Its graveyard half carries the same axis, so the answer is that half's.
  Pool.CardsInGraveyardAnd _ scope -> zoneScopeSlot scope

-- The slot a ZoneScope names, if it names one. Both slot-named arms do, and the
-- dependency is the same one either way: what this pool offers turns on how
-- another slot of the same announcement was answered.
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

-- CR 601.2c: the number a slot's COMPUTED count reads on this board -- Mogis's
-- Marauder's "up to X target creatures ... where X is your devotion to black".
--
-- Evaluated against the SOURCE and the caller's perspective, exactly as
-- slotContext evaluates CR 202.3's computed bound beside it and for the same
-- reason: the count is one number for the whole slot rather than a question
-- about a candidate. The context is that function's with no bound of its own,
-- which is what keeps this non-circular -- a count and a bound are two numbers on
-- one slot, and neither reads the other.
--
-- `seed` is the announcement's own bindings, so a count can read what the
-- object already carries before any target is chosen: Miasma Demon's reflexive
-- "up to that many target creatures" (CR 603.12) counts the cards its arming
-- resolution discarded -- a GROUP binding, which slotContext's slot map holds
-- beside the targets (Binding.objectsBySlot). Proved by Miasma Demon's
-- scenario, "CR 603.12 whole card".
--
-- An id that has left the battlefield reads its last known information (CR
-- 608.2h), as slotContext's bound does: Grand Ossuary's division counts the
-- dead creature's power (Parun.PlanechaseSpec's "CR 801.18 Grand Ossuary's
-- dying creature's controller ...").
--
-- A number the board cannot supply reads zero, SlotCount.at's posture: an "up to"
-- count of zero is a slot answered with no targets, which is what CR 601.2c gives
-- a count nobody can name.
--
-- CR 601.2c: "once the number of targets ... is determined, that number doesn't
-- change, even if the information used to determine the number of targets does".
-- Nothing stores the determined number, and it holds anyway because no reader of
-- a count stands after the announcement window: the gates run before it,
-- selectionLegal runs at CR 601.2e on the board the offer was built from, and the
-- CR 707.10c / 115.7d re-target counts the recipients the object already has
-- (Resolve.Effect.chooseNewTargetsFor) rather than asking a count again.
countingBy :: Maybe AbilityName.AbilityName -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> GameState.GameState -> Quantity.Type.Quantity -> Natural.Type.Natural
countingBy reader perspective seed source gs =
  Integer.toNaturalSaturating
    . Maybe.fromMaybe 0
    . Quantity.evaluate (Projection.viewWithLastKnownAnywhere gs) (slotContext reader perspective False seed (Game.acquisitionFor reader source gs) source Nothing gs) gs source

-- CR 601.2c: the number of targets a slot's own text fixes ("in some cases, the
-- number of targets will be defined by the spell's text"), for a slot that
-- requires at least one. Nothing for a range, an X and zero, whose number is an
-- announcement.
--
-- What CR 707.10c's re-choice offers a spell that became a copy of a card and so
-- announced nothing (Transcantation's ruling: "it stops having any targets").
fixedCount :: TargetSlot.TargetSlot -> Maybe Natural.Type.Natural
fixedCount slot = case TargetSlot.count slot of
  SlotCount.Printed (TargetCount.MkTargetCount n (Just m)) | n == m && n > 0 -> Just n
  _ -> Nothing

-- CR 601.2c: the range of numbers this slot may be answered with on this board
-- -- the printed count, narrowed by how many legal recipients there actually
-- are. A caster cannot announce more targets than they can then choose legally,
-- and a slot whose range has collapsed to a single number is not a variable
-- number of targets at all ("in some cases, the number of targets will be
-- defined by the spell's text").
--
-- The board narrowing is the WHOLE ceiling for "any number of target ..."
-- (Soulfire Eruption), which prints no maximum -- TargetCount.ceilingOn is where
-- the two cases meet.
--
-- `x` is the value announced at CR 601.2b, which a slot counting "each of X
-- target creatures" or "up to X target ..." reads instead of a printed range
-- (SlotCount.at). It comes in as a number rather than being read off the board
-- here because CR 601.2b's announcement is not recorded anywhere yet -- the
-- object is put on the stack carrying it only after CR 601.2c is done. Nothing
-- is a gate asking before the announcement, which reads every count (countAt).
--
-- `capacity` is how many of the slot's legal recipients ONE announcement could
-- name, which is the slot's own candidate count for every slot but a
-- graveyard-scoped one -- see slotCapacities.
--
-- `counting` answers a slot counted by a COMPUTED number ("up to X target
-- creatures ... where X is your devotion to black", Mogis's Marauder) -- see
-- countingBy, which every caller builds from the board it is judging on.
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
-- announcement could name -- the number the count is measured against, both when
-- the offer is built (chooseTargets, selectionLegal) and when a mode's
-- fillability is judged (fillableModesGiven).
--
-- For every slot whose pool names no other slot this is just how many candidates
-- it has: the whole legal set is one coherent answer, and nothing narrows it.
--
-- A ZoneScope.InSlot pool is the exception, and the reason this function
-- exists. legalSetsGiven offers it the UNION over the graveyards of every player
-- the named slot could still take, which is a superset of any one coherent
-- answer -- CR 400.1 gives each player their own graveyard, so a card in one
-- player's is unreachable beside another player. The most such a slot can be
-- answered with is therefore the largest total over the player selections the
-- named slot itself admits: the graveyards are pairwise disjoint, so that is the
-- sum of the `k` largest per-player counts, where `k` is the most targets the
-- named slot may be answered with. (Every printing in the pool names exactly one
-- player, so `k` is 1 and this is a maximum; the general form costs a sort.)
--
-- Anything in the legal set that is in NO candidate player's graveyard is added
-- back whole: Pool.CardsInGraveyardAnd's partner is scoped by nothing, so a
-- coherent answer may take every partner candidate it offers beside the
-- cards from one graveyard.
--
-- The named slot's own capacity is its plain candidate count rather than another
-- pass through here, which is what makes this terminate: legalSetsGiven's second
-- pass already answers a slot naming a dependent slot with nothing.
--
-- A slot whose `together` asks for one zone is narrowed the same way, to the
-- most of its candidates one graveyard holds. data/scenarios/activate's Nullmage
-- Advocate case proves it.
slotCapacities :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> Maybe Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName Natural.Type.Natural
slotCapacities counting x slots sets gs =
  let legalOf name = Map.findWithDefault Set.empty name sets
      capacity name slot = min (scoped name slot) (min (togetherCapacity slot (legalOf name)) (totalCapacity slot (legalOf name)))
      -- TargetSlot's `total`: the most of the legal set that fit under the
      -- ceiling together, which is the lightest of them taken in order
      -- (totalRefused). A ceiling reading an X not yet announced (CR 601.2b)
      -- narrows nothing, countAt's posture.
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
              -- The scope names a slot this announcement does not declare -- CR
              -- 603.2's trigger bindings reach a pool as `seed` and never as a
              -- slot. Nothing here can bound such a slot's answers, so the
              -- candidate count stands, which is what it was before this function
              -- existed.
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
-- (CR 115.1) and asked of each such seat in turn -- Cuombajj Witches' first
-- target is its controller's and its second an opponent's.
--
-- ONE OFFER, many prompts. Every group is narrowed from the same `sets`, built
-- once by the caller off the board before any answer, so CR 601.2c's one
-- announcement still holds of what may be named; what the split changes is
-- which seat is asked, and for a slot whose Filter reads that seat
-- (SlotChooser.slot), askChooser's narrowing to it. A later group
-- therefore cannot be offered less because an earlier one answered, and the joint check (selectionLegal,
-- jointlyCoherent) is still taken over the whole announcement afterwards.
--
-- The controller's slots go first, together (Ord on Maybe; CR 601.7b, CR
-- 602.3b), and the rest follow one by one, in the chooser's own order and then
-- the slot's, deterministic for a replay. One by one because each "of an
-- opponent's choice" is its own choice of opponent (CR 601.7a; Volcanic
-- Offering's ruling of 2014-11-07), proved by
-- data/scenarios/target/volcanic-offering-s-two-choices-go-to-two-different-opponents.json.
--
-- WHO a group's seat is reads the answers of the groups before it: Mogg
-- Assassin's "that opponent" is the controller of the creature its controller
-- just named (HolderOfBound over the first slot). Only the seat does -- the
-- offer and every count still read `seed` alone. A chooser naming a slot a
-- LATER group answers finds it unbound and asks nobody.
-- data/scenarios/target/cr-602-3b-mogg-assassin-s-second-target-is-chosen-by-the-first-target-s-controller.json
-- proves it.
--
-- TWO object ids, and they differ on the ability roads. `oid` is the STACK
-- OBJECT this announcement is being made for, which is what a prompt names and
-- what a CR 115.1 chooser prompt hangs on. `source` is CR 113.7's source of the
-- ability -- the object that generated it -- which is the object a computed
-- count's Quantity is evaluated against, and the same id the caller's
-- selectionLegal is handed, so the offer and the check cannot disagree about one
-- number -- Parun.TargetSpec's "CR 113.7 an activated ability's computed count
-- reads the source's counters, not the ability's" is the proof. For a SPELL the
-- two are one object (CR 113.7's first sentence).
--
-- `seed` is the announcement's own bindings, the map the caller's legalSets and
-- selectionLegal are handed, so a computed count reads the same environment at
-- the offer and at the check -- see countingBy.
--
-- Beside the announcement, the cards CR 406.4's draws picked out of piles,
-- which the caller reveals once paid for (drawFromPiles), and the seat that
-- announced each slot, which announceDivision asks.
chooseTargets :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Set.Set ObjectId.ObjectId, Map.Map SlotName.SlotName PlayerId.PlayerId)
chooseTargets reader pid oid source seed x slots sets = do
  let groups = Map.fromListWith Set.union (fmap (\(name, slot) -> (fmap (\chooser -> (SlotChooser.player chooser, name)) (TargetSlot.chooser slot), Set.singleton name)) (Map.toList slots))
  Foldable.foldlM
    ( \(chosen, drawn, seats) (named, mine) -> do
        seat <- chooserOf pid oid source (Map.unionWith Binding.mergeBinding (fmap Binding.toRecipients chosen) seed) named
        case seat of
          -- CR 601.2c has nobody to announce with, where a game of one seat has no
          -- opponent under an "of an opponent's choice" slot. The slots go unanswered,
          -- which the callers' own gate then refuses (CR 601.2e, CR 602.2, CR
          -- 603.3d's removal).
          Nothing -> pure (chosen, drawn, seats)
          Just chooser -> do
            (answer, cards) <- askChooser reader pid chooser oid source seed x slots sets mine
            pure (Map.union chosen answer, Set.union drawn cards, Map.union seats (Map.fromSet (const chooser) mine))
    )
    (Map.empty, Set.empty, Map.empty)
    (Map.toAscList groups)

-- CR 115.1 with CR 601.2c: which seat announces the slot a chooser is on, or
-- the controller's slots.
--
-- Nothing on the slot is the rule's default and asks nobody -- the controller
-- announces. Any other PlayerRef is read by Players.named, off `seed` -- the
-- bindings the announcement already holds, which for a triggered ability are
-- CR 603.2's event bindings (Curse of Inertia's "that attacking player") and
-- for a later chooser the earlier choosers' targets (chooseTargets) -- with
-- CR 608.2h's last-known controller (Necrotic Plague's "its controller", the
-- creature that died). SEVERAL seats are a choice the CONTROLLER makes, CR
-- 801.5a's example being the rule text that says so ("choosing Rob as the
-- opponent who picks the other target"); one seat is elided, and none leaves
-- the slots unanswered.
--
-- A relation's offer is Players.chooserOffer rather than Players.named, for CR
-- 801.5c alone: a seat outside the controller's range (CR 801.5a) chooses only
-- where nobody in the relation is in range. A seat that has left (CR
-- 104.3a) never chooses: a relation passes it over, and one a reference names
-- is replaced (CR 800.4g, Players.standIns), proved by the scenario
-- cr-800-4g-pandemonium-s-target-and-may-pass-to-another-opponent. The
-- range is Plane.rangePerspective of `source` (CR 113.7's, not the stack object
-- `oid`), so a planar source's reaches the whole table (CR 801.18), proved by
-- data/scenarios/planechase/grand-ossuary-a-seat-outside-the-planar-controller-s-range-chooses-and-divides.json.
chooserOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe (PlayerRef.PlayerRef, SlotName.SlotName) -> Game.Type.Game (Maybe PlayerId.PlayerId)
chooserOf controller oid source seed chooser = do
  gs <- State.get
  case chooser of
    Nothing -> pure (Just controller)
    Just (who, slot) -> Players.chooseOne controller oid (Just (OpponentPurpose.Announces slot)) (chooserSeats controller source seed (Just who) gs)

-- The seats a slot's chooser could be, chooserOf's offer: the controller alone
-- for the default. admittedListGiven offers a seat-binding slot the union over
-- them.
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
-- A slot whose count the card or the board already fixes is not offered at the
-- first prompt, there being one legal answer. A count the prompt does not offer
-- -- below the slot's floor or past its ceiling on the recipients offered -- is
-- an illegal announcement (CR 601.2c): it binds the slot to the object itself,
-- which CR 115.5 makes an illegal target, so the callers' selectionLegal refuses
-- it and CR 601.2e (602.2b) rewinds the announcement, a trigger asking again
-- (CR 603.3d). That is the web client's withdrawal
-- (Parun.Play.Protocol.withdrawalOf). A count the prompt offers but the board's
-- coherent range (slotCapacities) does not is clamped back into it, the same
-- game as answering its nearest end.
-- Neither prompt is raised when it has nothing to ask: the second not when
-- every slot's count is the number of recipients it is offered.
--
-- `mine` is the slots THIS seat announces; `slots` and `sets` stay whole, since
-- slotCapacities resolves a ZoneScope.InSlot pool against the named slot wherever
-- it sits -- another chooser's included.
--
-- The perspectives are two different questions and split here. CR 406.4's
-- "allowed to look at" is the CHOOSER's, so piledOffer takes them; CR 109.5's
-- "you" for a computed count belongs to the ability, so countingBy takes the
-- controller whoever hands in the answer.
--
-- The OBJECTS split the same way. `oid` names the stack object in every prompt;
-- `source` is CR 113.7's, the object a computed count reads -- see chooseTargets.
--
-- The answer is NOT validated here -- `selectionLegal` below is that, asked by
-- the callers that reverse an announcement (CR 601.2e, CR 602.2).
askChooser :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Natural.Type.Natural -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Set.Set ObjectId.ObjectId)
askChooser reader controller chooser oid source seed x slots sets mine = do
  gs <- State.get
  let decider = Decide.deciderFor chooser gs
      counting = countingBy reader (Just controller) seed source gs
      counted = fmap (siblingCountOffered (\bindings -> countingBy reader (Just controller) bindings source gs) x seed slots sets) slots
      most slot = TargetCount.most . SlotCount.at counting x . TargetSlot.count =<< Map.lookup slot counted
      -- CR 801.5a: a chooser names only what lies in their own range as well as
      -- the controller's, which `sets` already holds to.
      offered = Map.mapWithKey (\slot -> piledOffer (most slot) (Just chooser) gs . inChooserRange source chooser gs . chosenBySeat slot) sets
      -- CR 601.2c: a slot whose Filter reads its own chooser (SlotChooser.slot)
      -- is offered what it admits with this seat bound, out of the union
      -- admittedListGiven offered over every seat that could have announced it.
      chosenBySeat slot = case Map.lookup slot slots of
        Just targetSlot
          | Set.member slot mine,
            Just bound <- SlotChooser.slot =<< TargetSlot.chooser targetSlot ->
              Set.intersection (admittedGiven reader (wholePools gs) (Just controller) False (Map.insert bound (Binding.toPlayer chooser) seed) (Game.acquisitionFor reader source gs) source targetSlot gs)
        _ -> id
      ranges = Map.restrictKeys (Map.intersectionWith (announcedRange counting (Just x)) counted (slotCapacities counting (Just x) counted offered gs)) mine
      variable = Map.keysSet (Map.filter (uncurry (/=)) ranges)
      offers = Map.restrictKeys (Map.intersectionWith (\targetSlot legal -> (SlotCount.at counting x (TargetSlot.count targetSlot), legal)) counted offered) variable
  announced <-
    if Map.null offers
      then pure Map.empty
      else Game.choose (Prompt.AnnounceTargets decider chooser oid offers)
  let unoffered = Map.keys (Map.filter id (Map.intersectionWith (\(count, legal) n -> n < TargetCount.least count || n > TargetCount.ceilingOn (Natural.length legal) count) offers announced))
      counts =
        Map.filter (> 0) $
          Map.mapWithKey
            (\slot (lo, hi) -> max lo (min hi (Map.findWithDefault lo slot announced)))
            ranges
      asked = Map.intersectionWith (,) counts offered
      -- TargetSlot's `selection`: a slot randomness fills is drawn among every
      -- recipient it is offered, players and objects in one draw (Goblin Test
      -- Pilot's ruling: every legal target equally likely), one
      -- Prompt.RandomTarget per target, and kept out of the chooser's prompt.
      -- Proved by
      -- data/scenarios/goblin-test-pilot-deals-2-damage-to-a-target-drawn-at-random-among-players-and-objects.json.
      atRandom name = maybe False ((== CardSelection.AtRandom) . TargetSlot.selection) (Map.lookup name slots)
      (random, decided) = Map.partitionWithKey (\name _ -> atRandom name) asked
      -- Every slot taking all it is offered admits one answer, so it is bound
      -- unasked. Should that answer fail the joint check, no other passes either.
      forced = Foldable.all (\(n, legal) -> Natural.length legal == n) decided
  case unoffered of
    slot : _ -> pure (Map.singleton slot (Set.singleton (Recipient.ToObject oid)), Set.empty)
    []
      | Map.null asked -> pure (Map.empty, Set.empty)
      | otherwise -> do
          picked <- traverse (\(n, legal) -> fmap Set.fromList (Game.drawDistinct Prompt.RandomTarget n (Set.toAscList legal))) random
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
          pure (fmap fst drawn, foldMap snd drawn)

-- Whether a player's choice filled any slot of an announcement
-- (BecameTarget.chosen), which a draw at random (TargetSlot.selection) does
-- not: docs/decisions/which-targets-trigger-psychic-battle.md.
--
-- Unprinted: one announcement mixing a chosen slot with a random one, whose
-- random target this would count as chosen; Parun.CardSpec's "no ability mixes
-- a target drawn at random with a chosen one" keeps it out of card data.
playerChose :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool
playerChose slots chosen =
  let drawn = Map.filter ((== CardSelection.AtRandom) . TargetSlot.selection) slots
   in not (Foldable.all Set.null (Map.withoutKeys chosen (Map.keysSet drawn)))

-- The players who selected one or more of an announcement's targets at random
-- (TargetSlot.selection), `seats` being chooseTargets'. A card CR 406.4 draws
-- out of a pile its chooser named is none
-- (docs/synthetic-readings/whether-a-target-drawn-from-a-face-down-pile-is-selected-at-random.md).
drewTargets :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set PlayerId.PlayerId
drewTargets slots seats chosen =
  let drawn = Map.filter ((== CardSelection.AtRandom) . TargetSlot.selection) slots
      filled = Map.filter (not . Set.null) (Map.intersection chosen drawn)
   in Set.fromList (Map.elems (Map.intersection seats filled))

-- CR 601.2d: each divided slot's announced division, asked once CR 601.2c's
-- targets are fixed, every target getting at least one. Asked of the seat that
-- chose the slot's targets (`seats`, from chooseTargets; the controller where
-- it names none): Grand Ossuary's "its controller distributes", proved by
-- data/scenarios/planechase/grand-ossuary-a-seat-outside-the-planar-controller-s-range-chooses-and-divides.json.
-- The total still counts from the controller's perspective (CR 109.5). Not
-- raised where only one division exists -- a total equal to the targets, or one
-- target of a slot dividing all its total -- the options being
-- indistinguishable.
--
-- Nothing where an answer does not divide the total, or up to it, among exactly
-- those targets: an illegal announcement, which the cast and activation roads reverse
-- (CR 601.2e, 602.2b) and a trigger's placement removes (CR 603.3d) rather than
-- repairing. The web client's withdrawal (Parun.Play.Protocol.withdrawalOf) is
-- such an answer; Parun.ProtocolSpec's "CR 734.1 a seat withdraws a spell at
-- its division" proves the cast's reversal.
announceDivision :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Type.Natural)))
announceDivision reader pid oid source seed slots seats chosen = do
  gs <- State.get
  let counting = countingBy reader (Just pid) seed source gs
      divide bound divider total targets
        | Natural.length (NonEmpty.tail targets) + 1 == total = pure (Just (Map.fromList (fmap (\r -> (r, 1)) (NonEmpty.toList targets))))
        | Foldable.null (NonEmpty.tail targets), bound == DivisionBound.Exactly = pure (Just (Map.singleton (NonEmpty.head targets) total))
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
          Just targets -> fmap Just (divide bound (Map.findWithDefault pid slot seats) (counting quantity) targets)
      )
      (Map.mapMaybe (\targetSlot -> fmap (\quantity -> (quantity, TargetSlot.dividedBound targetSlot)) (TargetSlot.divided targetSlot)) slots)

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
-- order offered. What a replay with no recorded answer reads; legal wherever the total covers the targets, which CR
-- 601.2d's own cap (divisionCap) guarantees.
defaultDivision :: Dividing.Dividing -> NonEmpty.NonEmpty Recipient.Recipient -> Map.Map Recipient.Recipient Natural.Type.Natural
defaultDivision dividing targets =
  let rest = NonEmpty.tail targets
      whole total = Map.fromList ((NonEmpty.head targets, Natural.minusSaturating total (Natural.length rest)) : fmap (\r -> (r, 1)) rest)
   in case dividing of
        Dividing.Total total -> whole total
        Dividing.UpTo total -> whole total
        Dividing.Parts parts -> Map.fromList (zip (NonEmpty.toList targets) (NonEmpty.toList parts))

-- CR 601.2d: the most targets a divided slot may be announced with -- each must
-- receive at least one, so no more than the total. Nothing for an undivided
-- slot.
divisionCap :: (Quantity.Type.Quantity -> Natural.Type.Natural) -> TargetSlot.TargetSlot -> Maybe Natural.Type.Natural
divisionCap counting = fmap counting . TargetSlot.divided

-- CR 406.4's second half, taken over one slot's legal set as a prompt is built:
-- a candidate this chooser may not name specifically -- a card exiled face down
-- that they are not allowed to look at -- is replaced by the PILE it sits in,
-- "otherwise, they may choose a pile of face-down exiled cards".
--
-- A SUBSTITUTION rather than an addition, which is the rule's "otherwise": the
-- pile is what the chooser gets INSTEAD of the card. Each pile is offered once
-- per card the slot may draw out of it -- the fewer of the pile's size and the
-- slot's most (`most`, Nothing for no maximum) -- so a slot wanting two exiled
-- cards can name one pile twice, CR 115.3 restricting the card each draw names
-- rather than the pile. A single-target slot is offered each pile once, so the
-- copies of a pile are never an indistinguishable choice there. Parun.ExileSpec's
-- "CR 406.4 a slot wanting two cards names one pile twice" and "CR 707.10c a
-- copy wanting two cards names one pile twice" are the proofs.
--
-- Taken here rather than in the pool, because the two halves of rule 406.4 are
-- about different moments: legality is the card's (basePoolGiven's exile arm),
-- and only the ANNOUNCEMENT is narrowed. Every caller that raises a prompt over
-- a target set owes this call -- Parun.Engine.Resolve.Effect's
-- chooseNewTargetsFor and changeTargetsFor are the others -- or it would offer
-- by name what the rule says may not be named.
--
-- Applied to the set the slot's Filter already narrowed, so a pile reaches the
-- offer only where at least one of its cards is a legal target. That is CR
-- 601.2c rather than a narrowing of rule 406.4: a pile no card of which the slot
-- admits is an announcement that cannot be legal however the draw falls, and
-- Riftsweeper's "target face-up exiled card" is the case in the pool --
-- Parun.ExileSpec's "Riftsweeper's printed face-up qualifier refuses the foretold
-- card even to alice, offering no pile in its place". What the pile stands FOR is
-- not narrowed: drawFromPiles draws over the whole pile, and CR 601.2e judges the
-- card it drew.
--
-- The gate reads only what its chooser may see, CR 406.3a being the reason: a
-- face-down card has no characteristics, so the only filters that can admit one
-- ask about public facts -- who owns it (CR 108.3), whether it is face down.
-- Parun.Engine.Projection.View.baseCharacteristics is what makes that true of
-- parun's own answer, and the exile scenario "CR 406.3a the flashback card
-- exiled face down has no flashback to be targeted by" proves it: a slot wanting
-- flashback admits no card of a face-down pile, so no pile is
-- offered for it at all.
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

-- CR 406.4: "and then a card is chosen at random from within that pile" -- every
-- pile an announcement named, replaced by the card the draw picked out of it, so
-- what CR 601.2c records as a target is a card and nothing downstream of this
-- ever meets a pile. A pile named twice is drawn from twice, the second draw
-- over the cards the first left.
--
-- Prompt.RandomObject is the draw, which is the engine asking rather than
-- rolling, and Game.ask rather than Game.choose: randomness is not CR 104.4b's
-- optional action, so a loop containing a draw out of a pile stays a loop of
-- mandatory actions.
--
-- THE WHOLE PILE, and not the slot's legal set: rule 406.4 draws first and the
-- announcement is judged after, so a slot whose Filter refuses the card the draw
-- named has made an illegal announcement and CR 601.2e reverses the casting.
-- Narrowing here instead would make the draw incapable of failing, and would
-- weight it towards the cards the chooser wanted. What comes back is judged by
-- selectionLegal at CR 601.2c (a cast, an activation) and by
-- Parun.Engine.Resolve's own gate at the CR 707.10c / 115.7d re-target.
--
-- A TRIGGER's placement (Parun.Engine.Engine.placeBorne) judges it by
-- selectionLegal too, so a card the draw named that the slot's own filter
-- refuses is an illegal announcement there as well; what differs is the remedy,
-- CR 603.3d importing rules 601.2c-d and not 601.2e's reversal, so that road
-- re-asks. Riftsweeper is the pool's one triggered exile slot and its "face-up
-- exiled card" is offered no pile, so no card reaches it.
--
-- Elided at one member and skipped at none, the posture the three randomness
-- prompts over a candidate list take (Parun.Engine.Resolve's RandomObject and
-- RandomPlayer, Parun.Engine.Engine's RandomFirstPlayer): a one-card pile
-- leaves nothing to draw, and CR 702.143e makes every foretold card such a
-- pile. Filtered rather than trusted, so an answer naming a card outside the
-- pile falls back to the first of them: an interpreter's answer is not a
-- player's choice, and the gates below judge what the draw named rather than
-- which pile it came out of -- so a card smuggled in from another pile passes
-- them wherever the slot is unqualified, rule 406.4 keeping every exiled card
-- legal for one.
--
-- A draw out of a pile whose members have gone is DROPPED rather than kept: an
-- answer holding it is short by one target, which selectionLegal then refuses
-- under CR 601.2e. Keeping it would record a pile as a target.
--
-- Answers the cards it drew beside the whole answer: CR 406.4 reveals them once
-- the casting or activation is paid for, which is Parun.Engine.Cast's and
-- Parun.Engine.Activate's to do
-- (docs/synthetic-readings/whether-a-target-drawn-out-of-a-face-down-pile-is-revealed.md).
-- Nothing reveals here, so nobody sees the card during CR 601.2g-h.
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
-- Parun.Engine.Exile.pileOf sorts into this pile. Ascending by object id, which is
-- Set.toList's order and is what the draw is offered.
--
-- Read off the ZONE rather than off the slot's legal set, which is the whole of
-- what makes the draw the rule's: a card the Filter refuses is in the pile like
-- any other, and drawFromPiles says what judges it afterwards.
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
-- elide at one option. Parun.Engine.Resolve.Common's resolution-time choices
-- and Parun.Engine.Event.Core's EntryPrice.PutExiledIntoGraveyard ask it.
--
-- The pile offered, and drawn from, is its cards the instruction admits
-- (docs/decisions/a-resolution-time-draw-out-of-a-face-down-pile.md), so the
-- draw always names a pick.
--
-- Unprinted: an "up to" choice over face-down exiled cards is asked by name
-- through pickCounted's `several`; MTGJSON's AtomicCards (2026-12-05) has no
-- card choosing "up to" N cards from exile but face-up ones (Ashiok, Nightmare
-- Muse). Face-down is board state, so no lint can fence it.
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

-- CR 601.2c: is this answer a legal filling of these slots? Each slot answered
-- with a number of targets its count allows, nothing named that was not offered,
-- and each recipient still one its own slot admits. A slot may be absent when
-- zero is a number it allows -- that is zero targets chosen, and CR 115.6's last
-- clause is what makes it a legal announcement rather than a missing one.
-- Those checks are selectionAdmitted's; on top of them, the rule's
-- requirements are obeyed as far as any admitted answer could (demandsObeyed).
--
-- Measured against the BOARD-NARROWED range, the one chooseTargets offered: a
-- caster who could not find three legal targets has not announced an illegal
-- number, they were never offered it.
--
-- THE JOINT CHECK is selectionAdmitted's third conjunct, and it is what makes
-- CR 601.2c's one announcement a whole answer rather than an order: a slot
-- that names another slot was OFFERED the union over that slot's candidates
-- (legalSetsGiven), so membership in `sets` alone would let a caster take a
-- card from one player's graveyard while targeting another -- or name one creature in both of Fall of
-- the Hammer's slots, which the card's "another" forbids, against CR 601.2c's
-- default. Re-deriving the dependent slots against `chosen` under `seed` --
-- exactly the derivation CR 608.2b will make at resolution, which reads the
-- object's whole binding environment -- judges the announcement as the single
-- act the rule makes it, with neither slot resolved before the other.
-- jointlyJudged is which slots those are, in both readings.
--
-- An announced COUNT is measured against slotCapacities rather than against the
-- union, so a caster is never offered more targets for a graveyard-scoped slot
-- than one graveyard can supply. What the joint check below still catches is
-- WHICH recipients were named, not how many.
--
-- `seed` is the announcement's OWN bindings, the same map the offer was computed
-- against (legalSets) -- CR 601.2b's X for a cast and for an activation alike
-- (CR 602.2b), and CR 603.2's event bindings for a trigger, whose placement
-- reaches this whole check through CR 603.3d's import of rules 601.2c-d
-- (Parun.Engine.Engine.placeBorne). The joint check joins it UNDER the chosen
-- targets, exactly as
-- legalSetsGiven's second pass does, so the re-derivation reads the same
-- environment the offer did: a slot's CR 202.3
-- computed bound reading Binding.variableX (Parun.TargetSpec's "CR 601.2c the
-- joint check re-derives a jointly judged slot against the announced X") is
-- answerable here rather than vacuously unmeetable, and the offer and this
-- re-check cannot disagree about one announcement.
--
-- The seed reaches the BINDINGS and not jointlyJudged's `declared`: that argument
-- is the announcement's declared slot names, and its own haddock is why a slot
-- filter naming a seed entry must stay out of this check.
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
            -- The count the slot DEMANDS, unnarrowed by the board -- unlike the
            -- ceiling beside it, which the board is entitled to lower (a caster
            -- cannot choose more targets than there are). CR 601.2c gives no such
            -- relief on the minimum: an announcement that cannot be filled makes the
            -- casting or the activation illegal, and CR 601.2e returns the game to
            -- before it was proposed.
            --
            -- Where the count is printed, `fillableModes` refused the mode before
            -- the announcement began and this bound is the same number
            -- announcedRange narrowed to. Where it is CR 601.2b's X, that gate ran
            -- before the value existed and read every count, so this is the only
            -- place an X announced above what the board can supply is caught --
            -- Parun.CombatSpec's "CR 601.2c announcing more X than there are
            -- creatures reverses the whole activation" proves it.
            demanded = TargetCount.least (SlotCount.at counting x (TargetSlot.count targetSlot))
            size = Natural.length picked
         in -- CR 601.2d: each target of a divided slot receives at least one, so
            -- an announcement naming more targets than the total is illegal --
            -- Rolling Thunder's ruling, "if X is 0, you can't choose any
            -- targets". Judged here rather than narrowed out of the offer, the
            -- announced X's posture above.
            -- data/scenarios/divide's Rolling Thunder case proves it.
            Set.isSubsetOf picked legal && size >= demanded && size <= hi && Foldable.all (size <=) (divisionCap counting targetSlot)
   in Set.isSubsetOf (Map.keysSet chosen) (Map.keysSet sets)
        && Foldable.and (Map.elems (Map.mapWithKey slotLegal slots))
        && jointlyCoherentGiven kind reader requirements (wholePools gs) perspective False seed source slots chosen gs
        -- CR 802.2a: one defending player, whom the targets chose.
        && Foldable.all ((<= 1) . Set.size) (targetsChoseDefending source slots chosen gs)

-- CR 601.2c's requirements: does `chosen` obey as many of the effects saying
-- an object must be chosen (Parun.Engine.TargetRestriction.demands, Standard
-- Bearer's) as any announcement `admitted` accepts? Only the announcing
-- player's own slots count: a slot another seat chooses (CR 115.1) is not
-- "that player" choosing. data/scenarios/target's
-- standard-bearer-counts-only-the-targets-the-bound-player-chooses proves it.
-- Nor is a slot filled at random
-- (docs/decisions/a-target-chosen-at-random-is-drawn-past-a-targeting-requirement.md).
--
-- Each slot's count is the one announced, which `chosen` holds: CR 601.2c
-- fixes it before the targets are chosen, so an announcement of no targets
-- obeys every requirement.
--
-- The aimer's controller is `perspective`, CR 113.8's activator, whoever
-- controls the source. The CR states it and no scenario observes it: none
-- activates another player's permanent's ability under a requirement.
--
-- A SEARCH, taken only where `chosen` meets fewer requirements than the offer
-- could: the announcing player's slots are walked (aimingsBy), each aiming
-- merged with the other seats' answers and asked of `admitted`. A member of a
-- jointly judged slot is its own class, since the joint check tells it apart
-- (standard-bearer-holds-out-for-a-pair-the-joint-check-admits proves it);
-- the rest are classed by which requirements they meet. A triggered ability
-- is not bound (Standard Bearer's ruling) by the rows' `kind`, and a changed
-- or copied target is not because neither road asks selectionLegal.
demandsObeyed :: StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bool) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
demandsObeyed kind requirements perspective source slots sets admitted chosen gs =
  let rowsInForce = TargetRestriction.rows gs
      b = Snapshot.whole gs
      aimerView = (Projection.viewOfObjectGiven (Snapshot.projected b) (Snapshot.grants b) source gs) {Filter.controller = perspective}
      required = TargetRestriction.demands (Snapshot.projected b) (Snapshot.grants b) rowsInForce kind requirements aimerView gs
      own = Map.keysSet (Map.filter (\slot -> Maybe.isNothing (TargetSlot.chooser slot) && TargetSlot.selection slot /= CardSelection.AtRandom) slots)
      met recipients = Foldable.length (filter (\demand -> Foldable.any demand (Maybe.mapMaybe Recipient.objectOf (Set.toList recipients))) required)
      score selection = met (Set.unions (Map.elems (Map.restrictKeys selection own)))
      held = score chosen
      ownSets = Map.restrictKeys sets own
      declared = Map.keysSet slots
      joint = Map.keysSet (Map.filter (jointlyJudged declared) slots)
      signature recipient =
        ( if Foldable.any (\name -> Set.member name joint && Set.member recipient (Map.findWithDefault Set.empty name ownSets)) (Set.toList own) then Just recipient else Nothing,
          fmap (\demand -> maybe False demand (Recipient.objectOf recipient)) required
        )
      ranges = Map.fromSet (\name -> let n = Natural.length (Map.findWithDefault Set.empty name chosen) in (n, n)) own
      others = Map.withoutKeys chosen own
      better = filter (\selection -> score selection > held && admitted selection) (fmap (\aiming -> Map.union aiming others) (aimingsBy id signature ranges ownSets))
   in Foldable.null rowsInForce
        || Foldable.null required
        || held >= met (Set.unions (Map.elems ownSets))
        || Foldable.null better

-- CR 601.2c's JOINT CHECK on its own: every jointly judged slot re-derived
-- against what the whole announcement chose, under `seed`. Two callers, and
-- between them the moments an announcement over declared slots is accepted --
-- selectionLegal above -- CR 601.2e's cast, CR 602.2's activation and CR
-- 603.3d's trigger placement alike -- and
-- Parun.Engine.Resolve.Common.chooseNewTargetsFor (the CR 707.10c / 115.7d re-target,
-- through jointlyIllegal). The
-- re-derivation is exactly the one CR 608.2b will make at resolution, so a
-- selection this admits cannot be one resolution then drops.
--
-- Only the WHICH question, never the how many: a count is measured against
-- slotCapacities by selectionLegal, and the CR 707.10c / 115.7d caller has no
-- count to judge at all, its re-target taking the recipients the object has.
jointlyCoherent :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
jointlyCoherent kind reader requirements perspective seed source slots chosen gs = Foldable.all Set.null (jointlyIllegal kind reader requirements perspective seed source slots chosen gs)

-- The same check, answering WHICH chosen recipients it refuses, per jointly
-- judged slot. CR 115.7d's re-target needs the set rather than the verdict: an
-- unchanged target already refused before the change may stand.
jointlyIllegal :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
jointlyIllegal kind reader requirements perspective seed source slots chosen gs =
  jointlyIllegalGiven kind reader requirements (wholePools gs) perspective False seed source slots chosen gs

-- The same answers on a board the caller already walked -- see
-- legalRecipientsGiven, whose `unannounced` this passes through: True for a gate
-- asking ahead of CR 601.2b's X (Parun.Engine.Cast.castAimable).
jointlyCoherentGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
jointlyCoherentGiven kind reader requirements pools perspective unannounced seed source slots chosen gs = Foldable.all Set.null (jointlyIllegalGiven kind reader requirements pools perspective unannounced seed source slots chosen gs)

-- By object, as CR 608.2b's own re-check (stillLegalAlone) is, since CR 115.7d's
-- unchanged targets may be tagged as they were when chosen.
jointlyIllegalGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Bool -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
jointlyIllegalGiven kind reader requirements pools perspective unannounced seed source slots chosen gs =
  let bindings = Map.union (fmap Binding.toRecipients chosen) seed
      refused slot targetSlot =
        let picked = Map.findWithDefault Set.empty slot chosen
         in Set.union
              (Recipient.withoutReferents picked (legalRecipientsGiven kind reader requirements pools perspective unannounced bindings (Game.acquisitionFor reader source gs) source targetSlot gs))
              (Set.union (togetherRefused (Game.acquisitionFor reader source gs) source targetSlot picked gs) (totalRefused (countingBy reader perspective seed source gs) targetSlot picked gs))
   in Map.mapWithKey refused (Map.filter (jointlyJudged (Map.keysSet slots)) slots)

-- CR 601.2c: the targets a slot's `together` refuses as a whole -- every one of
-- them when they do not share what it names, or two of them share what it
-- keeps apart, since no one of them is the illegal one. Judged at each road
-- jointlyIllegalGiven serves, the announcement and CR 115.7's change of
-- targets, and at CR 608.2b's (stillLegalAmong), where one zone has nothing
-- left to re-check: a card leaving its graveyard is illegal on its own (CR
-- 400.7), and a card's graveyard is its owner's (CR 400.3).
-- data/scenarios/target's Behold the Sinister Six! case proves `Differing`, and
-- its V.A.T.S. cases `Sharing`, which a lone target satisfies whatever it holds
-- (V.A.T.S.'s ruling, 2024-03-08).
--
-- An OfChosenSubtype slot is judged against the subtype `source` recorded
-- (announceChosenSubtype), each target on its own, once there is one: CR
-- 608.2b's re-check and CR 115.7's change of targets, a copy's included (CR
-- 707.10). Before it, at the announcement, the targets must have one in common.
-- The scenarios named for Selective Snare prove both.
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
  [] -> Set.fromList (filter (Subtype.Engine.inFamily family) Subtype.Engine.everyInRules)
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
-- targets have in common, among those the announced targets share, recorded
-- on the spell as Event.chooseQuality records a resolution's, so
-- togetherRefused and Filter.HasChosenSubtype read it. Selective Snare's
-- ruling (2018-10-05) has the type chosen before the targets; asked after
-- them, among the types they share, the same announcements are legal.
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

-- One target's values on a `Differing` or `Sharing` axis (Filter.differingOf),
-- off its CR 613 projection, so a split card's two names count (CR 201.2a). Nothing for a
-- target with no name where names are kept apart (CR 201.2b), or a player.
differingValues :: DifferentIn.DifferentIn -> GameState.GameState -> Recipient.Recipient -> Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
differingValues axis gs recipient = Recipient.objectOf recipient >>= objectDiffering (Set.singleton axis) gs

-- One object's values on a group's DifferentIn axes (Filter.differingOf), read
-- off the CR 613 projection, so a split card's two names count (CR 201.2a) and
-- a star's power is its characteristic-defining ability's number (CR 208.2a,
-- 604.3): Search.differentIn, ChosenCardFromAmong.differentIn,
-- Sacrifice.differentIn and DiscardCards.differentIn.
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

-- CR 601.2c: the targets a slot's `total` refuses as a whole -- every one of
-- them when their weights sum past its ceiling, togetherRefused's posture and
-- its roads, and CR 608.2b's too (stillLegalAmong).
-- data/scenarios/target's Fire Lord Sozin cases prove it.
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
-- with its player -- the owner, CR 400.3 -- and a shared one alone. Nothing for
-- a player.
zoneHolding :: GameState.GameState -> Recipient.Recipient -> Maybe (Zone.Zone, Maybe PlayerId.PlayerId)
zoneHolding gs recipient = do
  oid <- Recipient.objectOf recipient
  obj <- Game.lookupObject oid gs
  let zone = Object.zone obj
  pure (zone, if Zone.shared zone then Nothing else Just (Object.owner obj))

-- CR 601.2c: is there ONE announcement that fills every slot at once, rather than
-- a minimum each slot can meet by itself? jointlyJudged's filter and bound halves
-- are what make the two questions differ -- Fall of the Hammer's victim slot
-- excludes whatever its dealer slot names, so a board holding one creature fills
-- each slot alone and no announcement at all.
--
-- The POOL half is not asked here: slotCapacities already narrows a
-- ZoneScope.InSlot slot to what one coherent answer could reach, and the caller
-- measures against that.
--
-- TWO WAYS a slot reads a sibling reach this search, and they are the two
-- legalSetsGiven's second pass answers against the union of everything the
-- named slot could take at once and so OVERSTATES: the FILTER's ("another"), and
-- the CR 202.3 computed BOUND's --
-- Synthetic Measured Refrain's victim slot measured against three creatures its
-- "up to two" gauge slot can never all hold. Without the bound half a mode with
-- no legal announcement is offered and every announcement reverses at CR 601.2e,
-- which is what CR 700.2a forbids.
--
-- A SEARCH rather than a number: the slots a reader names are assigned every
-- subset of every size their own count could be announced at, and an assignment
-- passes when every reading slot then still has its own minimum available (and,
-- where a reader was itself assigned, holds what it was assigned). A slot naming
-- nothing is left out of the enumeration, its own set already being exact.
--
-- EVERY SIZE rather than just the minimum, because the two halves need opposite
-- ends of the range: "another" is narrowest at the maximum, and a bound counting
-- the named slot's members is widest there. The range is announcedRange's, the
-- one chooseTargets would offer, so an assignment this search accepts is one a
-- caster could really announce. Every slot a sibling FILTER names in
-- `data/cards/` is counted exactly one -- Bioshift's, Fate Transfer's and
-- Resourceful Defense's `from`, Fall of the Hammer's and Itzquinth's `dealer`,
-- and Synthetic Hammer Refrain's `dealer` per occurrence -- so for those the
-- range is one size and the product is a handful of re-derivations. Of the
-- slots a sibling's BOUND names, Spawnbroker's `yours` is counted one, Measured
-- Refrain's gauge "up to two", Synthetic Counted Verdict's "up to three",
-- Synthetic Wide Verdict's "any number" and Synthetic Announced Verdict's X.
--
-- A slot counted by CR 601.2b's X is searched at
-- every size before the X is announced, since the announcement could make any
-- of them (Parun.TargetSpec's "CR 601.2b a sibling-count bound over X targets
-- is searched at every X").
--
-- A lone reader whose bound is a bare Members count is answered EXACTLY first,
-- from membersBoundValues, with no search at all (Parun.TargetSpec's "CR 601.2c
-- a pair of victims must share one count, past the cap too"; for a modal
-- trigger, data/scenarios' synthetic-wide-muster-offers-only-its-legal-mode-on-a-wide-board). Any other shape
-- is searched, CAPPED at subsetBudget assignments, past which the mode is judged
-- fillable: a false offer the caster takes back with nothing changed (CR
-- 601.2c, 601.2e, 734.1). selectionLegal judges every announcement exactly.
-- Parun.TargetSpec's "CR 601.2c past the cap a non-Members sibling-count mode
-- is offered, and the attempt is reversed" proves it.
--
-- Unprinted: an exact answer past the cap for a bound folding over a sibling in
-- any shape but membersGauge's (another aggregation, a filter or pool reading
-- the sibling, a gauge that is itself a reader), which CR 700.2e's other
-- chooser and CR 603.3c's modal trigger could observe. Parun.AbilitySlotLintSpec's
-- "no card writes a sibling bound only the capped search answers" keeps it out
-- of card data.
jointlyFillableGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Bool
jointlyFillableGiven kind reader requirements pools perspective seed source slots sets gs =
  let declared = Map.keysSet slots
      reads_ = siblingReads declared
      readers = Map.filter (not . Set.null . reads_) slots
      -- The slots being ENUMERATED: the ones a reader names, a reader that is
      -- itself named included.
      named = Map.restrictKeys slots (foldMap reads_ readers)
      counting = countingBy reader perspective seed source gs
      announced = Binding.amountOf Binding.variableX seed
      demanded slot = TargetCount.least (countAt counting announced (TargetSlot.count slot))
      legalOf name = Map.findWithDefault Set.empty name sets
      -- The sizes ONE announcement could name this slot at, measured against
      -- slotCapacities for that function's reason rather than against the union.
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
              let legal = legalRecipientsGiven kind reader requirements pools perspective True bindings (Game.acquisitionFor reader source gs) source slot gs
               in Set.isSubsetOf (Map.findWithDefault Set.empty name chosen) legal
                    && Natural.length legal >= demanded slot
         in Foldable.and (Map.elems (Map.mapWithKey admits readers))
      -- Lazy, so only the visited prefix and one assignment past it are built.
      (visited, beyond) = List.genericSplitAt subsetBudget assignments
      exact = case Map.elems readers of
        [reader_] -> do
          values <- membersBoundValues counting announced (boundValueUnder reader perspective True source gs reader_) seed declared slots sets reader_
          pure (Foldable.any (\k -> Natural.length (legalRecipientsGiven kind reader requirements pools perspective True seed (Game.acquisitionFor reader source gs) source reader_ {TargetSlot.amount = Just (Quantity.Type.Literal k)} gs) >= demanded reader_) values)
        _ -> Nothing
   in Map.null readers || Maybe.fromMaybe (Foldable.any coherent visited || not (Foldable.null beyond)) exact

-- The subsets of exactly this size, ascending, which is the shape the search
-- above enumerates one slot's candidate answers in. Empty when the set is
-- smaller than the size asked for, since no answer of that size exists.
subsetsOfSize :: (Ord a) => Natural.Type.Natural -> Set.Set a -> [Set.Set a]
subsetsOfSize n xs
  | n == 0 = [Set.empty]
  | otherwise = case Set.minView xs of
      Nothing -> []
      Just (h, t) -> fmap (Set.insert h) (subsetsOfSize (n - 1) t) <> subsetsOfSize n t

-- CR 700.2a/b: the modes an earlier choice bars `ability` of `source` from
-- choosing again, which "can't be chosen" exactly as an unfillable mode can't.
-- A source gone answers from its last known information (CR 113.7a), and
-- ThisTurn bars only a mode stamped with this turn's number.
rememberedModes :: (Acquisition.Acquisition, StackedAbility.StackedAbility) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
rememberedModes ability modal source gs =
  let chosenBefore = maybe Map.empty (Map.findWithDefault Map.empty ability) (Game.liveOrLastKnown Object.chosenModes LastKnown.chosenModes source gs)
   in case Modal.memory modal of
        ModeMemory.NoMemory -> Set.empty
        ModeMemory.ObjectLifetime -> Map.keysSet chosenBefore
        ModeMemory.ThisTurn -> Map.keysSet (Map.filter (== TurnRegisters.turnNumber (GameState.turn gs)) chosenBefore)

-- CR 700.2a/b: rememberedModes' writer, stamping `chosen` with this turn's
-- number on `source`, or on its last known information once it is gone (CR
-- 113.7a), which data/scenarios'
-- genku-future-shaper-dying-with-four-others-still-makes-each-token-once proves.
-- Nothing for a modal that remembers nothing.
rememberModes :: (Acquisition.Acquisition, StackedAbility.StackedAbility) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> ObjectId.ObjectId -> Seq.Seq ModeIndex.ModeIndex -> GameState.GameState -> GameState.GameState
rememberModes ability modal source chosen gs
  | Modal.memory modal == ModeMemory.NoMemory = gs
  | otherwise =
      let stamped = Map.fromList (fmap (\mi -> (mi, TurnRegisters.turnNumber (GameState.turn gs))) (Foldable.toList chosen))
          remember = Map.insertWith Map.union ability stamped
       in Game.overLiveOrLastKnown
            (\o -> o {Object.chosenModes = remember (Object.chosenModes o)})
            (\lk -> lk {LastKnown.chosenModes = remember (LastKnown.chosenModes lk)})
            source
            gs

-- CR 700.2a: the mode indices every one of whose target slots can be filled --
-- that is, has at least as many legal recipients as its count demands (a mode
-- with no slots is trivially fillable). Self-exclusion against the SOURCE
-- ("another target creature" on a creature's own ability) is honored because it
-- lives in the slot's own Filter. Shared by spells (Cast) and abilities
-- (Activate/Engine).
--
-- Each slot is asked against slotCapacities, which is what a single coherent
-- announcement could reach through the slot's own POOL, and then the mode as a
-- whole is asked against jointlyFillableGiven, which is the FILTER and BOUND
-- halves -- Fall of the Hammer is unfillable off a board holding one creature,
-- rather than fillable slot by slot and reversed at CR 601.2e.
--
-- `extra` is the slots EVERY mode carries in addition to its own -- CR 303.4a's
-- enchant slot, declared by the card rather than by a mode, which castability
-- must see or an Aura with no legal creature would be offered for casting and
-- then taken back (CR 601.2c, 601.2e). An ability has no enchant slot and
-- passes Map.empty.
fillableModes :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
fillableModes kind reader requirements perspective seed source extra modal gs =
  fillableModesGiven kind reader requirements (wholePools gs) perspective seed source extra modal gs

-- The same set on a board the caller already walked -- see legalRecipientsGiven.
-- This is the half Action.legalActions' activation gate wants: it asks this
-- question once per permanent, and the wrapper above takes a whole-board sweep
-- apiece to answer it (#716).
fillableModesGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
fillableModesGiven kind reader requirements pools perspective seed source extra modal gs =
  let ms = Foldable.toList (Modal.modes modal)
      fillable i m =
        if slotsFillableGiven kind reader requirements pools perspective seed source (Map.union extra (Mode.targetSlots m)) gs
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
-- fillableModes' one mode at a time already answers it. Shadrix Silverquill's
-- "each mode must target a different player" is the reading;
-- data/scenarios' shadrix-silverquill-asks-nothing-where-no-pair-can-target-different-players
-- proves it.
--
-- Unprinted: a spell or activated ability whose modes exclude each other's
-- targets, which the cast and activation roads would need this weeding for
-- (CR 700.2a); Parun.AbilitySlotLintSpec's "no spell or activated ability
-- reads a sibling mode's target slot" keeps it out of card data.
announceableSelections :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> GameState.GameState -> Maybe [Seq.Seq ModeIndex.ModeIndex]
announceableSelections kind reader requirements perspective seed source modal legal selection gs =
  let announceable chosen = slotsFillableGiven kind reader requirements (wholePools gs) (Just perspective) seed source (Modal.Engine.modesTargetSlots chosen modal) gs
   in if crossModeReads modal
        then Just (filter announceable (Modal.Engine.selections legal selection))
        else Nothing

-- CR 115.6 / 601.2c: can these target slots be filled by one legal
-- announcement? fillableModesGiven's question of one mode, and
-- announceableSelections' of several.
slotsFillableGiven :: StackObjectKind.StackObjectKind -> Maybe AbilityName.AbilityName -> [TargetSlot.TargetSlot] -> Pools -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> GameState.GameState -> Bool
slotsFillableGiven kind reader requirements pools perspective seed source unannounced gs =
  let counting = countingBy reader perspective seed source gs
      announced = Binding.amountOf Binding.variableX seed
      slots = maybe id (\p -> announcedSlots p source gs) perspective unannounced
      -- CR 601.2b's other FLOOR, the one `short` below cannot spell: a
      -- slot's CR 202.3 computed bound that reads a number the seed cannot
      -- supply states no bound at all rather than an unmeetable one (see
      -- Filter.boundUnannounced). Permissive is the floor's direction for a
      -- bound as X=0 is for a count, and both are the same question -- is
      -- there SOME value of the announcement under which this mode is
      -- fillable -- so Stir the Grave's mode is refused for an empty
      -- graveyard and for nothing else. A bound the seed DOES answer narrows
      -- here as it always did.
      --
      -- FIVE of the six callers ask before that announcement exists: CR
      -- 601.2b names the modes before the X, so Cast's three (castable's
      -- targetable, entwineOffer, castProposed's mode gate) and Activate's
      -- two (activatableGiven, activateAbility's mode gate) all run first.
      -- The sixth, Parun.Engine.Engine.placeBorne, hands in CR 603.2's
      -- bindings, which ARE the announcement -- so for it this is not a
      -- floor but a widening: a trigger's bound its own event bindings
      -- cannot answer is judged fillable here and then admits nothing at CR
      -- 603.3d.
      --
      -- No card can write one, and the pairing rather than the constructor
      -- is why: Parun.CardSpec's "every slot a triggered ability reads is
      -- bound for its condition" subtracts Event.eventBindingSlots from the
      -- read side, and Resolve.modeSlots reports a slot's `amount` reads into
      -- it -- the ones a PlayerRef buried in the number names included -- so
      -- a bound naming a slot the condition does not supply fails "no
      -- dangling triggered-ability slot" before it can reach a board.
      -- Venerable Warsinger is the pool's one such bound, and its condition's
      -- arm supplies Binding.eventAmount unconditionally.
      sets = legalSetsGiven kind reader requirements pools perspective True seed source slots gs
      declared = Map.keysSet slots
      -- A slot judged against no sibling (jointlyJudged) is answered by its
      -- own legal set alone, whose size is then its capacity, and that size
      -- is asked only up to the floor: the first `floorOf slot` legal
      -- recipients are enough, and the rest are never judged (#1448).
      enough slot =
        let demand = floorOf slot
         in demand == 0
              || not (Foldable.null (List.genericDrop (demand - 1) (legalRecipientListGiven kind reader requirements pools perspective True seed (Game.acquisitionFor reader source gs) source slot gs)))
      -- CR 601.2d: each target of a divided slot gets at least one, so a total
      -- under the count's minimum leaves no legal announcement. A total reading
      -- an X not yet announced (CR 601.2b) refuses nothing, slotCapacities'
      -- posture: a fence, no card pairing one with a minimum.
      -- data/scenarios/captain-america-first-avenger-is-not-offered-with-only-an-equipment-of-mana-value-0.json
      -- proves it.
      divisible slot =
        (Maybe.isNothing announced && Foldable.any (Set.member Binding.variableX . QuantitySlot.allSlots) (TargetSlot.divided slot))
          || Foldable.all (floorOf slot <=) (divisionCap counting slot)
      -- CR 115.6 / 601.2c: a slot is unfillable when the board cannot supply
      -- the MINIMUM its count demands. An "up to one" slot with no legal
      -- recipient demands none, and is answered with zero targets.
      --
      -- A mode whose every floor is zero is filled by announcing no
      -- target at all, which no sibling's filter or bound can refuse, so
      -- its slots are not judged even jointly (#6472).
      filled
        | Foldable.all ((== 0) . floorOf) slots = True
        | not (Foldable.all divisible slots) = False
        | not (Foldable.any (jointlyJudged declared) slots) = Foldable.all enough slots
        | otherwise =
            not (Foldable.or (Map.elems (Map.intersectionWith short slots (slotCapacities counting announced slots sets gs))))
              && jointlyFillableGiven kind reader requirements pools perspective seed source slots sets gs
      -- CR 601.2b: a slot counting the announced X demands no target until that
      -- announcement exists (countAt), and a seed's X where it holds one (CR
      -- 702.37f's turned-face-up trigger). A printed floor (Face.minimumX,
      -- CostComponent.VariableAtLeast) is not read here, so this gate is the looser
      -- one, and the announced X is judged again once named (above).
      --
      -- Measured against slotCapacities rather than the candidate count, for that
      -- function's reason: a graveyard-scoped slot is offered the union over the
      -- named slot's players, and a minimum no ONE of those graveyards can supply
      -- is a mode with no legal announcement rather than a fillable one.
      short slot capacity = capacity < floorOf slot
      floorOf slot = TargetCount.least (countAt counting announced (TargetSlot.count slot))
   in filled

-- CR 603.2: every target slot with its "that player" atoms baked against this
-- binding environment (Parun.Engine.Filter.bakeBound). The whole of what makes
-- "target creature that player controls" answerable, and it is applied at both
-- of CR 115's moments -- Parun.Engine.Engine.placeBorne's CR 603.3d choosing and
-- Parun.Engine.Resolve.resolveModes' CR 608.2b re-check -- so the rule re-judges
-- what the choice was offered against.
--
-- A REWRITE rather than a Context field, unlike the AMOUNT half of the same
-- environment (slotContext's boundAmounts): a player substituted into an atom
-- leaves the slot answerable by itself, where a bound reading CR 603.2's number
-- has to reach Parun.Engine.Quantity, which takes a Context and no bindings. The
-- order is not the one-announcement problem
-- that a slot depending on ANOTHER SLOT is
-- (Parun.Types.ZoneScope's InSlot, two passes in legalSetsGiven): a trigger's
-- event bindings are fixed before the ability is put on the stack, so nothing
-- being chosen now can change them.
bakeSlots :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
bakeSlots players = fmap (bakeSlot players)

-- The slot's `amount` is baked beside its Filter, and by the matching function:
-- CR 202.3's computed bound is a Quantity, and a Quantity names CR 603.2's
-- bindings through PlayerRef.InSlot exactly as a Filter names them through
-- HeldByBound. An unbaked one would be unanswerable where the filter beside
-- it is answerable. A REGRESSION FENCE rather than a proved behaviour: no
-- committed bound holds a PlayerRef.InSlot -- the pool's bounds name either
-- Quantity.LifeChanged against a PlayerRef.Relative, which baking leaves
-- alone, or Quantity.InSlot, which carries no PlayerRef at all -- so no board
-- today tells the two readings apart.
--
-- No object map: only the player half is baked here, as the Filter beside it
-- is, so a HolderOfBound stays a read of the slot.
bakeSlot :: Map.Map SlotName.SlotName PlayerId.PlayerId -> TargetSlot.TargetSlot -> TargetSlot.TargetSlot
bakeSlot players slot =
  slot
    { TargetSlot.filter = fmap (Filter.bakeBound players Map.empty Map.empty (const Nothing)) (TargetSlot.filter slot),
      TargetSlot.asCast = fmap (Filter.bakeBound players Map.empty Map.empty (const Nothing)) (TargetSlot.asCast slot),
      TargetSlot.amount = fmap (Quantity.bakeBound players Map.empty) (TargetSlot.amount slot),
      TargetSlot.divided = fmap (Quantity.bakeBound players Map.empty) (TargetSlot.divided slot),
      TargetSlot.total = fmap (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap (Quantity.bakeBound players Map.empty weight) (Quantity.bakeBound players Map.empty most)) (TargetSlot.total slot),
      -- CR 601.2c's count reads a Quantity of its own, so it is baked beside the
      -- bound for that field's reason: Mysterious Stranger's counts the instant
      -- and sorcery cards in "that graveyard", its perPlayer copy's player's. The
      -- scenario "cr-601-2c-mysterious-stranger-exiles-a-spell-card-from-each-
      -- graveyard-with-one-and-copies-one" proves it.
      TargetSlot.count = SlotCount.mapQuantity (Quantity.bakeBound players Map.empty) (TargetSlot.count slot)
    }

-- CR 601.2c's "for each opponent, ... up to one target ... that player controls"
-- at announcement: every perPlayer slot replaced by one copy per player its
-- relation names from `controller` (CR 801.5a's range included, which CR
-- 801.18 lifts for a planar source: Plane.rangePerspective), each under
-- Modal.perPlayerSlot's name and baked against its own player. Every other slot
-- passes through.
--
-- Every copy is announced, its player's candidates or none: its count decides.
-- An "up to one" copy with nothing to target is asked nothing (askChooser). A
-- required one cannot be filled, so the mode is unfillable and the spell
-- uncastable or the trigger removed (CR 601.2c, 603.3d; Vaevictis Asmadi's
-- 2018-07-13 ruling). A copy whose computed count is zero for its player needs
-- no target and takes none ("each graveyard with an instant or sorcery card in
-- it", Mysterious Stranger). Parun.TargetPerPlayerSpec proves the first, the
-- target-per-player scenarios the others.
announcedSlots :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
announcedSlots controller source gs =
  splitPerPlayer (\_ each -> List.filter (PlayerRelation.holds (Game.teams gs) (PlayerSlot.players each) controller) (Players.table (Plane.rangePerspective source controller gs) gs))
    . fmap narrowedAsCast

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
-- fixes, nor when no target read against the role was chosen, which leaves
-- nothing the choice could change.
stampDefendingPlayers :: ObjectId.ObjectId -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
stampDefendingPlayers source slots chosen gs bindings = case targetsChoseDefending source slots chosen gs of
  Just chosenBy | not (Set.null chosenBy) -> Map.insert Binding.chosenDefendingPlayers (Binding.toPlayers chosenBy) bindings
  _ -> bindings

-- CR 802.2a: the defending players controlling the chosen targets of the slots
-- that read the role (settlesDefendingPlayer), or Nothing for a source CR 508.5
-- resolves "defending player" by. The rule allows ONE, so selectionLegal refuses
-- an announcement where this holds two; at most one, it is the choice the
-- targets forced. The scenario "synthetic-two-front-rally-targets-one-defending-
-- player-s-creatures" proves the refusal.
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

-- Every perPlayer slot as its copies, one per player `playersOf` names. Every
-- other slot unchanged.
splitPerPlayer :: (SlotName.SlotName -> PlayerSlot.PlayerSlot -> [PlayerId.PlayerId]) -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
splitPerPlayer playersOf =
  let split name slot = case TargetSlot.perPlayer slot of
        Nothing -> Map.singleton name slot
        Just each ->
          Map.fromList
            (fmap (\pid -> (Modal.Engine.perPlayerSlot name pid, bakePerPlayer (PlayerSlot.slot each) pid slot)) (playersOf name each))
   in Map.unions . Map.mapWithKey split

-- One copy of a perPlayer slot, its "that player" baked to `pid`: bakeSlot's
-- Filter atoms, and the pool's "that player's graveyard" too (ZoneScope.BoundPlayer),
-- so Sepulchral Primordial's copy offers only that player's graveyard.
--
-- The pool is baked HERE and not in bakeSlot, whose other callers bake a
-- TARGET player slot at CR 608.2b: there a ZoneScope.InSlot pool must keep reading
-- the re-validated binding, so a player who became an illegal target empties it.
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
   in baked {TargetSlot.pool = bakePool (TargetSlot.pool baked), TargetSlot.perPlayer = Nothing}

-- bakeSlots over a whole modal payload, for the caller that must bake BEFORE the
-- modes are chosen: CR 700.2b's mode selection asks which modes are fillable
-- (fillableModes), and an unbaked slot admits nothing, which would take a
-- perfectly fillable trigger off the stack under CR 603.3c.
bakeModal :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
bakeModal players modal =
  modal {Modal.modes = fmap (\m -> m {Mode.targetSlots = bakeSlots players (Mode.targetSlots m)}) (Modal.modes modal)}
