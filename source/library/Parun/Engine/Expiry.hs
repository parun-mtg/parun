{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- CR 611.2: the life cycle of a stored effect's duration. The ONLY module that
-- may case on Parun.Types.Expiry. It owns the transformation from the PRINTED
-- Duration to the STORED Expiry (`arm`) and every sweep that ends one.
--
-- Carriers whose duration a rule fixes hold no Expiry but are swept here too:
-- see clearedDetentions, clearedGoads and clearedSaddles.
--
-- CR 800.4c is NOT asked here:
-- Parun.Engine.Departure.exileOrphanedByEndedControl answers it off the board a
-- sweep leaves, after the action of a resolution
-- (Parun.Engine.Resolve.Common.observeAction) or at the next CR 117.5 settle.
module Parun.Engine.Expiry where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.DieResult as DieResult
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Stored as Stored
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.ActiveEvasion as ActiveEvasion
import qualified Parun.Types.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DieResult as DieResult.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Held as Held
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.StatedEffect as StatedEffect
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepEdge as StepEdge
import qualified Parun.Types.StepOccurrence as StepOccurrence
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredKind as StoredKind
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.WaitingPeriod as WaitingPeriod
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit

-- CR 611.2: the moment a duration BEGINS. `controller` is the effect's
-- controller (CR 109.5's "you"), and `source` the object the effect comes from.
-- Nothing means the duration never started, so the effect does nothing and is
-- never stored (CR 611.2b).
--
-- `targets` is the resolution's binding environment, already filtered by CR
-- 608.2b: a CR 611.2b condition is baked against it HERE and only here (the
-- ForAsLongAs arm), and a window's reference is sampled from it. Empty for a
-- caller with no resolution behind it.
--
-- `resolution` is the object whose resolution stores this, Nothing reading as
-- the source itself (`resolving`). It names a CR 116.2c offer
-- (PaidExpiry.resolution), and says which acquisition's choices a slot's object
-- is read under (CR 607.2d, 607.5;
-- data/scenarios/copy/cr-607-5-a-grudgekeeper-ability-still-times-its-window-by-the-chosen-player-after-mirrorweave.json).
arm :: Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Duration.Duration -> GameState.GameState -> Maybe Expiry.Expiry
arm resolution targets controller source duration gs =
  let resolving = Maybe.fromMaybe source resolution
      reading = Game.readingAcquisition resolving source gs
      armedEvent limit event =
        EventExpiry.MkEventExpiry
          { EventExpiry.controller = controller,
            EventExpiry.limit = limit,
            EventExpiry.event = case event of
              DurationEvent.SourceTurnedFaceDown -> event
              DurationEvent.Planeswalked _ -> event
              DurationEvent.SourceExiledCard -> event
              DurationEvent.SourceLeftBattlefield -> event
              DurationEvent.SpellCast criterion -> DurationEvent.SpellCast (Filter.bakeBound (Binding.playersIn targets) Map.empty Map.empty (const Nothing) criterion)
              -- CR 400.7. Left standing where the slot is unbound: the card
              -- never arrived, so no cast of it can end the effect.
              DurationEvent.BoundCardCast slot -> maybe event DurationEvent.CardCast (Map.lookup slot (Binding.objectsIn targets))
              DurationEvent.CardCast _ -> event
              DurationEvent.DieRolled _ -> event
          }
   in case duration of
        Duration.UntilEndOfTurn -> Just Expiry.AtCleanup
        Duration.Indefinite -> Just Expiry.Never
        -- Alchemy's "perpetually": Never's lifetime under an arm a zone change can
        -- find (Parun.Engine.Event.Carry.perpetuate).
        Duration.Perpetual -> Just (Expiry.Perpetual (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)))
        -- CR 611.2a: a reference naming nobody stores nothing, as below.
        Duration.UntilNextTurnOf ref -> Expiry.AtTurnOf <$> seatOf reading source targets controller gs ref
        -- CR 611.2a. One armed during that very step outlives it. A reference
        -- naming several seats ends at the first of their turns to reach the
        -- step; one naming nobody stores nothing.
        --
        -- The controller of a bound object still in the game is NOT sampled:
        -- "its controller's next untap step" tracks the permanent (Ajani
        -- Vengeant and Elvish Hunter's rulings;
        -- orcish-farmer-follows-a-land-annexed-before-its-untap-step).
        --
        -- CR 500.5: "until the end of your next upkeep" ends as that step ENDS,
        -- in a later occurrence than the one current here; an upkeep added later
        -- this turn (CR 500.9) is one
        -- (halfdane-s-copy-ends-with-an-additional-upkeep-in-the-same-turn).
        --
        -- Unprinted: the end of a bound object's controller's step would need
        -- StepOfControllerOf to carry a StepOccurrence. Parun.EffectLintSpec's
        -- "no card ends a duration at the end of a bound object's controller's
        -- step" keeps it out of card data, so this arms nothing.
        Duration.UntilNextStepOf (NextStepOf.MkNextStepOf step ref edge) ->
          let endsAfter = case edge of
                StepEdge.Begins -> Nothing
                StepEdge.Ends -> Just (StepOccurrence.MkStepOccurrence (TurnRegisters.turnNumber (GameState.turn gs)) (Turn.phasesBegun (PhaseSelector.Step step) gs))
           in case (boundController targets gs ref, edge) of
                (Just oid, StepEdge.Begins) -> Just (Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf step oid))
                (Just _, StepEdge.Ends) -> Nothing
                (Nothing, _) -> (\seats -> Expiry.AtStepOf (StepOfSeats.MkStepOfSeats step seats endsAfter)) <$> seatsOf reading source targets controller gs ref
        -- CR 611.2a. The turn number is sampled so that a duration that began
        -- during the controller's own turn survives that turn's end (endsAt).
        Duration.UntilEndOfYourNextTurn ->
          Just (Expiry.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just controller) (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 611.2a: with no seat, the first turn numbered above this one ends
        -- it, whoever takes it (Peace Talks' 2004-10-04 ruling).
        Duration.UntilEndOfNextTurn ->
          Just (Expiry.AtEndOfTurnOf (AfterTurn.MkAfterTurn Nothing (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 611.2a. Nothing where the reference names nobody (CR 611.2b).
        Duration.UntilEndOfNextTurnOf ref ->
          fmap
            (\pid -> Expiry.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just pid) (TurnRegisters.turnNumber (GameState.turn gs))))
            (seatOf reading source targets controller gs ref)
        -- CR 611.2a. The controller of a bound object still in the game is NOT
        -- sampled: its seat is read live and pinned once its controller's
        -- declare attackers step has passed (pinAfterDeclareAttackers).
        Duration.DuringNextOf (NextWindowOf.MkNextWindowOf window ref) -> case window of
          NextWindow.Turn -> case boundController targets gs ref of
            Just oid -> Just (Expiry.DuringTurnOfControllerOf (AfterObjectTurn.MkAfterObjectTurn oid (TurnRegisters.turnNumber (GameState.turn gs))))
            Nothing ->
              fmap
                (\pid -> Expiry.DuringTurnOf (AfterTurn.MkAfterTurn (Just pid) (TurnRegisters.turnNumber (GameState.turn gs))))
                (seatOf reading source targets controller gs ref)
          -- No turn is sampled: no player receives priority during an untap step
          -- (CR 502.4), so nothing arms this inside the window it names.
          NextWindow.UntapStep -> fmap Expiry.DuringUntapStepOf (seatOf reading source targets controller gs ref)
          -- CR 506.1: the bound object's controller, read live
          -- (docs/decisions/whose-combat-phase-its-controllers-next-combat-phase-is-after-a-control-change.md),
          -- with no turn sampled: reachCombatPhase pins the row as a combat
          -- phase BEGINS, so one under way as this arms is not its next
          -- (docs/decisions/whether-a-combat-phase-under-way-is-its-controllers-next.md).
          --
          -- Unprinted: a combat-phase window counted against a seat would need
          -- an expiry naming one. Parun.EffectLintSpec's "no card counts a
          -- combat-phase window against a seat" keeps it out of card data, so
          -- this arms nothing.
          NextWindow.CombatPhase -> fmap Expiry.DuringCombatPhaseOfControllerOf (boundController targets gs ref)
        Duration.DuringYourNextTurn ->
          Just (Expiry.DuringTurnOf (AfterTurn.MkAfterTurn (Just controller) (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 611.2a / 500.7: named by its creation stamp, as
        -- Onset.FromThatExtraTurn names it. Nothing where no such turn is
        -- pending: the window cannot begin (CR 611.2b).
        Duration.DuringThatExtraTurn -> fmap Expiry.DuringExtraTurn (Turn.thatExtraTurn source controller gs)
        -- CR 611.2a / 500.8: named by its place in the schedule. Nothing where
        -- the anchor names no phase or no combat phase follows it.
        Duration.DuringThatCombatPhase anchor -> fmap Expiry.DuringAddedCombatPhase (Turn.addedCombatPhase anchor gs)
        -- BAKED: sweepConditional below re-reads the condition off the effect's
        -- SOURCE, whose bindings never held the resolution's slots, so an
        -- InSlot left standing would silently end the effect.
        --
        -- CR 611.2b's third sentence: a condition false here may still begin
        -- during the rest of the resolution, so the row is stored as yet to
        -- begin (While.unbegun). With no resolution behind it, nothing can.
        Duration.ForAsLongAs cond limit ->
          let baked = Condition.bakeBound targets cond
              -- CR 611.2b: ended and begun again while the spell or ability waited
              -- to resolve
              -- (data/scenarios/rubinia-soulsinger-untapped-and-retapped-in-response-keeps-only-the-second-creature.json).
              lapsed = (Map.lookup baked =<< Map.lookup resolving (Snapshots.waitingPeriods (GameState.snapshots gs))) == Just WaitingPeriod.Resumed
           in case (conditionHolds controller source baked gs, resolution) of
                (True, _) | lapsed -> Nothing
                (True, _) -> Just (Expiry.While (While.MkWhile controller baked Nothing limit))
                (False, Just _) -> Just (Expiry.While (While.MkWhile controller baked resolution limit))
                (False, Nothing) -> Nothing
        -- CR 500.5a / 511.2: the combat PHASE, never the end of combat step.
        Duration.UntilEndOfCombat -> Just (Expiry.AtEndOf PhaseSelector.CombatPhase)
        -- CR 500.5a / 611.2a: UntilEndOfYourNextTurn's samples.
        Duration.UntilEndOfCombatOnYourNextTurn ->
          Just (Expiry.AtEndOfCombatOn (AfterTurn.MkAfterTurn (Just controller) (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 116.2c. The SEAT is baked: a Licid's "you" is the player who
        -- activated the ability (CR 109.5, 602.2a) and must not follow the
        -- source's control afterwards. A payer naming nobody offers nothing.
        Duration.UntilPaid (UntilPaid.MkUntilPaid payer cost orEvent) ->
          fmap (\pid -> Expiry.WhenPaid (PaidExpiry.MkPaidExpiry pid cost resolving (fmap (armedEvent WhileLimit.Unlimited) orEvent))) (seatOf reading source targets controller gs payer)
        -- CR 611.2a: Parun.Engine.PlayerEffect's spentByCast, spentByLandPlay and
        -- adaptIgnoringCounters end this, as does a delayed trigger's own firing
        -- (`usesLeft`). They read only a player effect on PlayerEffect.castUse's or
        -- adaptUse's axes or a delayed trigger, so Parun.EffectLintSpec refuses
        -- the duration on every other carrier and axis.
        Duration.UntilUsed slot limit -> Just (Expiry.WhenUsed slot limit)
        -- CR 611.2a: the seat CR 109.5 reads a cast's criterion from is baked, and
        -- so is any seat the criterion names by slot, since the sweep has no
        -- resolution to read one off.
        Duration.UntilEvent event limit ->
          Just (Expiry.OnEvent (armedEvent limit event))

-- CR 611.2b. The ONE reading arm, every sweep and Parun.Engine.WaitingPeriod
-- share.
conditionHolds :: PlayerId.PlayerId -> ObjectId.ObjectId -> Condition.Type.Condition -> GameState.GameState -> Bool
conditionHolds you source condition gs = Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just you) source) gs source condition

-- CR 611.2a: the object whose controller "its controller's next ..." names, a
-- bound object still in the game; Nothing for every other reference.
boundController :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe ObjectId.ObjectId
boundController targets gs ref = case ref of
  PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot
    | Just oid <- Map.lookup slot (Binding.objectsIn targets),
      Maybe.isJust (Game.lookupObject oid gs) ->
        Just oid
  _ -> Nothing

-- One stored row names one turn, so a reference naming several seats arms
-- nothing; no printing states such a window (Scryfall, 2026-09-25).
--
-- A controller is Projection.controllerAsMoved's, the read every other player
-- reference of the resolution of `source` makes, so an effect and its window
-- name one seat. Unprinted: a window counted against the last controller of a
-- card its own effect moved, the one board telling that from
-- controllerWithLastKnown.
--
-- Not cut to the controller's range: a window names a turn and affects nobody
-- (CR 801.10).
--
-- Candidate names nobody here: the per-player fold that states such a window
-- substitutes the member as Specific before arming (perSeat).
seatOf :: (ObjectId.ObjectId -> Acquisition.Acquisition) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId
seatOf acquisition source targets controller gs ref = case fmap Set.toList (seatsOf acquisition source targets controller gs ref) of
  Just [pid] -> Just pid
  _ -> Nothing

-- seatOf's reading without its cut to one.
seatsOf :: (ObjectId.ObjectId -> Acquisition.Acquisition) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe (Set.Set PlayerId.PlayerId)
seatsOf acquisition source targets controller gs ref =
  let given = Players.resolution (\x -> Projection.controllerAsMoved source x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) acquisition targets (Just controller) controller gs
   in case Players.named given {Players.reaches = const True} gs ref of
        Just pids@(_ : _) -> Just (Set.fromList pids)
        _ -> Nothing

-- CR 611.2a: for a duration naming a per-player fold's Candidate ("during THAT
-- PLAYER's next turn"), the duration with that member baked in as
-- PlayerRef.Specific. Nothing for one whose window is the same for every member.
perSeat :: Duration.Duration -> Maybe (PlayerId.PlayerId -> Duration.Duration)
perSeat duration = case duration of
  Duration.UntilEndOfNextTurnOf PlayerRef.Candidate -> Just (Duration.UntilEndOfNextTurnOf . PlayerRef.Specific)
  Duration.UntilEndOfNextTurnOf _ -> Nothing
  Duration.DuringNextOf (NextWindowOf.MkNextWindowOf window PlayerRef.Candidate) -> Just (Duration.DuringNextOf . NextWindowOf.MkNextWindowOf window . PlayerRef.Specific)
  Duration.DuringNextOf _ -> Nothing
  Duration.UntilEndOfTurn -> Nothing
  Duration.Indefinite -> Nothing
  Duration.Perpetual -> Nothing
  Duration.UntilNextTurnOf _ -> Nothing
  Duration.UntilNextStepOf _ -> Nothing
  Duration.UntilEndOfYourNextTurn -> Nothing
  Duration.UntilEndOfNextTurn -> Nothing
  Duration.DuringYourNextTurn -> Nothing
  Duration.DuringThatExtraTurn -> Nothing
  Duration.DuringThatCombatPhase _ -> Nothing
  Duration.ForAsLongAs _ _ -> Nothing
  Duration.UntilEndOfCombat -> Nothing
  Duration.UntilEndOfCombatOnYourNextTurn -> Nothing
  Duration.UntilPaid _ -> Nothing
  Duration.UntilUsed _ _ -> Nothing
  Duration.UntilEvent _ _ -> Nothing

-- CR 400.7: does a stored effect under this duration FOLLOW its objects across
-- a zone change, as Alchemy's "perpetually" does? Asked here because this
-- module is the only one that may case on Parun.Types.Expiry.
follows :: Expiry.Expiry -> Bool
follows = Maybe.isJust . followsSince

-- | When an effect that `follows` its objects began, as an event group: an
-- event of that group or a later one came after it.
followsSince :: Expiry.Expiry -> Maybe EventGroup.EventGroup
followsSince expiry = case expiry of
  Expiry.Perpetual began -> Just began
  _ -> Nothing

-- | `row` less when it began, which two effects alike otherwise may not share.
undated :: ContinuousEffect.ContinuousEffect card -> ContinuousEffect.ContinuousEffect card
undated row = case ContinuousEffect.expiry row of
  Expiry.Perpetual _ -> row {ContinuousEffect.expiry = Expiry.Perpetual EventGroup.first}
  _ -> row

-- | The stored effects that follow this object by name, oldest first.
following :: ObjectId.ObjectId -> GameState.GameState -> [ContinuousEffect.ContinuousEffect Card.Card]
following oid gs =
  let names row = case ContinuousEffect.affected row of
        Affected.TheseObjects oids -> Set.member oid oids
        _ -> False
   in List.sortOn ContinuousEffect.timestamp (filter (\row -> follows (ContinuousEffect.expiry row) && names row) (StoredEffects.continuousEffects (GameState.stored gs)))

-- CR 611.2a: has this duration's window BEGUN? A reader that asks only whether
-- the row was swept applies one that has not started yet early.
--
-- DuringTurnOf's bound needs no upper half: the row is dropped as its turn ends
-- (endsAt's `turnEnding`).
--
-- Parun.EffectLintSpec's windowOffends keeps a window off every carrier whose
-- reader does not ask this.
begun :: GameState.GameState -> Expiry.Expiry -> Bool
begun gs expiry = case expiry of
  Expiry.DuringTurnOf afterTurn ->
    Foldable.all (Turn.isActive gs) (AfterTurn.player afterTurn)
      && TurnRegisters.turnNumber (GameState.turn gs) > AfterTurn.turn afterTurn
  -- CR 502.3: open while that player's untap step is under way. A skipped untap
  -- step (CR 500.11) never is, so the window waits for the next one that runs.
  Expiry.DuringUntapStepOf pid -> Turn.isActive gs pid && TurnRegisters.phase (GameState.turn gs) == untapStep
  Expiry.DuringTurnOfControllerOf afterObjectTurn -> windowReached gs afterObjectTurn
  Expiry.DuringExtraTurn stamp -> TurnRegisters.extraTurnUnderWay (GameState.turn gs) == Just stamp
  -- CR 500.8: never open under this arm. reachCombatPhase rewrites the row to
  -- AtEndOf as the phase it names begins, and that arm is the open one.
  Expiry.DuringAddedCombatPhase _ -> False
  Expiry.DuringCombatPhaseOfControllerOf _ -> False
  Expiry.AtCleanup -> True
  Expiry.Never -> True
  Expiry.Perpetual _ -> True
  Expiry.While {} -> True
  Expiry.AtTurnOf _ -> True
  Expiry.AtStepOf _ -> True
  Expiry.AtStepOfControllerOf _ -> True
  Expiry.AtEndOfTurnOf _ -> True
  Expiry.AtEndOf _ -> True
  Expiry.AtEndOfCombatOn _ -> True
  Expiry.WhenPaid _ -> True
  Expiry.WhenUsed _ _ -> True
  Expiry.OnEvent _ -> True
  Expiry.Held held -> begun gs (Held.expiry held)

-- CR 611.2b: a "for as long as" duration armed false, which only a later
-- instruction of its resolution can begin (settleUnbegun).
unbegun :: Expiry.Expiry -> Bool
unbegun expiry = case expiry of
  Expiry.While w -> Maybe.isJust (While.unbegun w)
  _ -> False

-- CR 601.3: may this player use this object's exile permission right now? The
-- one question openPermissions and Parun.Engine.Cost's exile arm share, so a cast
-- allowed by some other permission outside this one's window is never priced by
-- it.
permissionOpen :: PlayerId.PlayerId -> ExilePlayPermission.ExilePlayPermission -> GameState.GameState -> Bool
permissionOpen pid permission gs =
  let source = ExilePlayPermission.source permission
   in ExilePlayPermission.player permission == pid
        && begun gs (ExilePlayPermission.expiry permission)
        && Foldable.all
          (Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just pid) source) gs source)
          (ExilePlayPermission.condition permission)

-- CR 601.3: the permissions `oid` holds that `pid` may use right now, oldest
-- first. A play is made under one, Parun.Engine.Cast.chooseHeldPermission's
-- answer, and a reader asking for one permission's terms reads the head of a
-- board narrowed to it (Parun.Engine.Cast.underHeld).
openPermissions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ExilePlayPermission.ExilePlayPermission]
openPermissions pid oid gs = filter (\permission -> permissionOpen pid permission gs) (foldMap Object.playPermissions (Game.lookupObject oid gs))

-- CR 611.2: a moment at which a stored duration can end. Each sweep below names
-- its moment, and endsAt alone says which expiries end there.
data Moment
  = -- | CR 514.2: the cleanup step, and whether "until end of turn" and "this
    -- turn" effects end at it (PlayerEffect.turnEffectsLast).
    Cleanup Bool
  | -- | CR 500.1 / 611.2a: the turn ends, after its last step.
    TurnEnded
  | -- | CR 611.2a / 800.4m: this seat's turn begins, or would have.
    TurnOf PlayerId.PlayerId
  | -- | CR 611.2a: this step of this player's turn begins.
    StepOf StepBegan.StepBegan
  | -- | CR 500.5: this step or phase ends.
    EndOf PhaseSelector.PhaseSelector
  | -- | CR 611.2b / 704.3: a settle re-reads every "for as long as" condition.
    --
    -- And whether an "until end of turn" effect kept past its time (Held) ends
    -- once nothing keeps it, as Cleanup's.
    Settle Bool
  | -- | CR 116.2c: the pay-to-end price this resolution's effects state was paid.
    -- Ends ALL of them: one printed sentence can store several.
    PaidFor ObjectId.ObjectId
  | -- | CR 611.2a: the effect was exercised (Quicken, Scout's Warning).
    Used
  | -- | CR 701.27b: this object was turned face down. Ends the effects it is
    -- the source of, PaidFor's grain.
    TurnedFaceDown ObjectId.ObjectId
  | -- | CR 601.2i: this card, under the id it had before CR 601.2a moved it,
    -- became cast as this spell.
    Cast ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 901.11: a player planeswalked, away from a plane (APlane) or from
    -- phenomena or nothing only (AnyCard).
    Planeswalked PlaneswalkedFrom.PlaneswalkedFrom
  | -- | CR 607.2a: an instruction of this object exiled a card for the player
    -- controlling it (CR 109.5's "you"), where one can be read. Ends that
    -- player's effects it is the source of.
    ExiledWith ObjectId.ObjectId (Maybe PlayerId.PlayerId)
  | -- | CR 706.2: a die came up so.
    Rolled (DieResult.Type.DieResult PlayerId.PlayerId)
  deriving (Eq, Show)

-- CR 611.2: does the expiry a row from `source` stores end at this moment? The
-- ONE test every sweep and every early ending asks.
endsAt :: GameState.GameState -> Moment -> ObjectId.ObjectId -> Expiry.Expiry -> Bool
endsAt gs moment source expiry =
  let atCleanup = case moment of
        Cleanup _ -> True
        _ -> False
      turnEffectsEnd = moment == Cleanup True
      settling = case moment of
        Settle _ -> True
        _ -> False
      departedTurnOf p = moment == TurnOf p && Foldable.notElem p (Game.stillPlaying gs)
      -- CR 500.1 / 725.1f: the turn ends. At its cleanup step, except that a turn
      -- whose phases are reversed (Topsy Turvy) takes that step second, so its
      -- cleanup step ends it only when nothing but cleanup steps is left
      -- (Turn.jumpToCleanup); otherwise Engine.takeNextTurn's TurnEnded does,
      -- after its last step. A CR 514.3a cleanup step added later finds the row
      -- gone.
      turnEnding =
        moment == TurnEnded
          || ( atCleanup
                 && ( not (TurnRegisters.phasesReversed (GameState.turn gs))
                        || Foldable.all (== Phase.Ending EndingStep.Cleanup) (TurnRegisters.remaining (GameState.turn gs))
                    )
             )
      namedTurnEnds = namedTurn turnEnding
      namedTurn at afterTurn =
        ( at
            && Foldable.all (Turn.isActive gs) (AfterTurn.player afterTurn)
            && TurnRegisters.turnNumber (GameState.turn gs) > AfterTurn.turn afterTurn
        )
          || Foldable.any departedTurnOf (AfterTurn.player afterTurn)
   in case expiry of
        Expiry.AtCleanup -> turnEffectsEnd
        -- CR 611.2a.
        Expiry.Never -> False
        Expiry.Perpetual _ -> False
        -- CR 514.2: a stated "until end of turn" ends it at cleanup as well.
        Expiry.While (While.MkWhile you cond Nothing limit) ->
          (settling && not (conditionHolds you source cond gs))
            || (turnEffectsEnd && limit == WhileLimit.UntilEndOfTurn)
        -- CR 611.2b: not yet begun, so nothing ends it; sweepConditional begins it
        -- or holds it off the board.
        Expiry.While (While.MkWhile _ _ (Just _) _) -> False
        Expiry.AtTurnOf p -> moment == TurnOf p
        -- CR 800.4m: a departed player's step never begins, so the duration
        -- ends where that turn would have, unless another named seat's step
        -- still can.
        --
        -- CR 500.5: one with an end edge ends in a later occurrence of the step
        -- than the one it began in: a later turn, or the same turn with the step
        -- begun more times (CR 500.9).
        Expiry.AtStepOf (StepOfSeats.MkStepOfSeats step seats endsAfter) ->
          ( case endsAfter of
              Nothing -> Foldable.any (\pid -> moment == StepOf (StepBegan.MkStepBegan step pid)) seats
              Just began ->
                moment == EndOf (PhaseSelector.Step step)
                  && Foldable.any (Turn.isActive gs) seats
                  && StepOccurrence.MkStepOccurrence (TurnRegisters.turnNumber (GameState.turn gs)) (Turn.phasesBegun (PhaseSelector.Step step) gs) > began
          )
            || (Foldable.any departedTurnOf seats && not (Foldable.any (\x -> Foldable.elem x (Game.stillPlaying gs)) seats))
        -- Read live. A phased-out permanent is not under its controller's control
        -- (CR 702.26d), so its step waits. Dropped as hygiene once its object is
        -- gone.
        Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf step oid) ->
          (atCleanup && Maybe.isNothing (Game.lookupObject oid gs))
            || ( Set.member oid (GameState.battlefield gs)
                   && Foldable.any (\pid -> moment == StepOf (StepBegan.MkStepBegan step pid)) (View.controllerOf oid gs)
               )
        -- CR 611.2a: at `turnEnding`, which is after the last step when Topsy
        -- Turvy has put the cleanup step early
        -- (docs/decisions/when-a-duration-until-the-end-of-a-turn-whose-phases-are-reversed-ends.md).
        -- CR 800.4m ends it where a departed player's next turn would have
        -- begun.
        Expiry.AtEndOfTurnOf afterTurn -> namedTurnEnds afterTurn
        -- CR 611.2a / 500.1. Its BEGINNING is `begun`'s half.
        Expiry.DuringTurnOf afterTurn -> namedTurnEnds afterTurn
        -- CR 500.5; a departed player's never begins (CR 800.4m).
        Expiry.DuringUntapStepOf pid ->
          (moment == EndOf (PhaseSelector.Step untapStep) && Turn.isActive gs pid) || departedTurnOf pid
        -- Unpinned. Ended as a turn that was its window but had no declare attackers
        -- step to pin it ends (CR 500.11, a skipped combat), and dropped as hygiene
        -- once its object is gone. Named by an object, so no seat's turn ends it.
        Expiry.DuringTurnOfControllerOf afterObjectTurn ->
          turnEnding
            && ( Maybe.isNothing (Game.lookupObject (AfterObjectTurn.object afterObjectTurn) gs)
                   || windowReached gs afterObjectTurn
               )
        -- CR 611.2a / 500.7: kept while the turn it names is pending, so the end
        -- of that turn -- popped as it began -- ends it, as does the first turn
        -- to end after CR 800.4k spent it unbegun. Hygiene: `begun` alone decides
        -- whether the row applies.
        Expiry.DuringExtraTurn stamp ->
          turnEnding && not (Foldable.any ((== stamp) . ExtraTurn.createdAt) (GameState.extraTurns gs))
        -- CR 611.2a / 500.8: reachCombatPhase ends or pins it as its phase is
        -- reached, so only a row whose phase the turn never reached (CR 725.1d) is
        -- left for the cleanup. Hygiene: `begun` never applies the row.
        Expiry.DuringAddedCombatPhase _ -> atCleanup
        -- CR 506.1: nothing ends it before reachCombatPhase pins it. Hygiene:
        -- dropped once its object is gone.
        Expiry.DuringCombatPhaseOfControllerOf oid -> atCleanup && Maybe.isNothing (Game.lookupObject oid gs)
        -- CR 500.5a: EQUALITY on the selector -- dropAtEndOf says why.
        Expiry.AtEndOf window -> moment == EndOf window
        -- CR 500.5 / 500.5a: the first combat phase of that turn to end ends
        -- it, so an added phase after it (CR 500.8) finds nothing. A turn with
        -- no combat phase takes it as the turn ends:
        -- docs/decisions/what-ends-a-duration-until-combat-on-your-next-turn-when-it-has-no-combat-phase.md.
        Expiry.AtEndOfCombatOn afterTurn ->
          namedTurn (moment == EndOf PhaseSelector.CombatPhase) afterTurn || namedTurnEnds afterTurn
        -- CR 116.2c: only a payment ends this, or the event stated beside it, and
        -- CR 800.4m does not reach it.
        Expiry.WhenPaid paid -> moment == PaidFor (PaidExpiry.resolution paid) || Foldable.any (endsAt gs moment source . Expiry.OnEvent) (PaidExpiry.orEvent paid)
        -- CR 611.2a: ended by its use, and at cleanup where it says "this turn".
        Expiry.WhenUsed _ limit -> moment == Used || (turnEffectsEnd && limit == WhileLimit.UntilEndOfTurn)
        -- CR 514.2: a stated "until end of turn" ends it at cleanup as well.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ _ WhileLimit.UntilEndOfTurn) | turnEffectsEnd -> True
        -- CR 611.2a / 701.27b. A source that has left the game's objects (CR
        -- 400.7) can never turn face down, so the row is dropped at the next
        -- settle: Parun.Engine.Interchangeable still reads every row's timestamp.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ DurationEvent.SourceTurnedFaceDown _) ->
          moment == TurnedFaceDown source || (settling && Maybe.isNothing (Game.lookupObject source gs))
        -- CR 611.2a / 601.2i, read off the spell from the baked seat. Not by its
        -- source leaving: the effect is a resolved one, which outlives it.
        Expiry.OnEvent (EventExpiry.MkEventExpiry you (DurationEvent.SpellCast criterion) _) -> case moment of
          Cast _ spell -> Filter.matches (Projection.sourceContext gs (Just you) source) (Projection.viewOfObject spell gs) criterion
          _ -> False
        -- CR 901.11 (Chaotic Aether's ruling: walking away from a phenomenon does
        -- not end one that wants a plane). Not by its source leaving: the effect
        -- is a resolved one, which outlives it.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ (DurationEvent.Planeswalked wanted) _) -> case moment of
          Planeswalked walked -> case wanted of
            PlaneswalkedFrom.AnyCard -> True
            PlaneswalkedFrom.APlane -> walked == PlaneswalkedFrom.APlane
          _ -> False
        -- CR 607.2a / 109.5. Not by its source leaving (Furious Rise's 2020-06-23
        -- ruling): the row names the old id, which a later object's exile can't
        -- end (CR 400.7).
        Expiry.OnEvent (EventExpiry.MkEventExpiry you DurationEvent.SourceExiledCard _) -> moment == ExiledWith source (Just you)
        -- CR 601.2i / 400.7: the very object the slot bound, so a card that left
        -- that zone first and was cast as a new object never ends it.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ (DurationEvent.CardCast card) _) -> case moment of
          Cast former _ -> former == card
          _ -> False
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ (DurationEvent.BoundCardCast _) _) -> False
        -- CR 706.2, off the final result, an ignored roll being none (CR 706.6).
        -- Not by its source leaving: the effect is a resolved one.
        Expiry.OnEvent (EventExpiry.MkEventExpiry you (DurationEvent.DieRolled watched) _) -> case moment of
          Rolled settled -> DieResult.answers (Game.teams gs) you watched settled
          _ -> False
        -- CR 702.26d: a phased-out source has not left. One that left before
        -- the row was armed ends it at the first settle, so the effect does
        -- nothing: Squidnapper's 2019-11-12 ruling.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ DurationEvent.SourceLeftBattlefield _) ->
          settling && Set.notMember source (GameState.battlefield gs) && Map.notMember source (GameState.phasedOut gs)
        -- CR 611.2b: kept from ending at a cleanup step while a permanent
        -- remains tapped, and once none does ended at once if such a step has
        -- passed (Grand Marshal Macie's rulings of 2022-10-07). Every other
        -- ending is the kept duration's own.
        Expiry.Held held
          | Foldable.any (remainsTapped gs) (Held.by held) -> endsAt gs (if atCleanup then Cleanup False else moment) source (Held.expiry held)
          | Held.due held, Settle True <- moment -> True
          | otherwise -> endsAt gs moment source (Held.expiry held)

-- CR 611.2b / 702.26f: a phased-out permanent can't be seen to remain tapped.
remainsTapped :: GameState.GameState -> ObjectId.ObjectId -> Bool
remainsTapped gs oid = Set.member oid (GameState.battlefield gs) && maybe False ((== TapState.Tapped) . Object.tapped) (Game.lookupObject oid gs)

-- CR 514.2: is this an "until end of turn" or "this turn" effect, which a
-- cleanup step ends unless told not to?
endsWithTurn :: GameState.GameState -> ObjectId.ObjectId -> Expiry.Expiry -> Bool
endsWithTurn gs source expiry = case expiry of
  Expiry.Held held -> endsWithTurn gs source (Held.expiry held)
  _ -> endsAt gs (Cleanup True) source expiry && not (endsAt gs (Cleanup False) source expiry)

-- CR 611.2b: the expiry kept from ending at cleanup while `holder` remains
-- tapped, beside whatever else keeps it.
heldBy :: ObjectId.ObjectId -> Expiry.Expiry -> Expiry.Expiry
heldBy holder expiry = Expiry.Held $ case expiry of
  Expiry.Held held -> held {Held.by = Set.insert holder (Held.by held)}
  _ -> Held.MkHeld {Held.by = Set.singleton holder, Held.due = False, Held.expiry = expiry}

-- CR 611.2b: the expiry less every holder no longer tapped, which can't keep it
-- again by becoming tapped again; the kept duration itself once none is left.
released :: GameState.GameState -> Expiry.Expiry -> Expiry.Expiry
released gs expiry = case expiry of
  Expiry.Held held ->
    let still = Set.filter (remainsTapped gs) (Held.by held)
     in if Set.null still then Held.expiry held else Expiry.Held held {Held.by = still}
  _ -> expiry

-- CR 514.2: a cleanup step that ends "until end of turn" effects has passed a
-- kept one by.
passedOver :: GameState.GameState -> ObjectId.ObjectId -> Expiry.Expiry -> Expiry.Expiry
passedOver gs source expiry = case expiry of
  Expiry.Held held | endsAt gs (Cleanup True) source (Held.expiry held) -> Expiry.Held held {Held.due = True}
  _ -> expiry

-- CR 603.7b: how many more times a delayed trigger triggers, Nothing for no
-- limit. With no stated duration it is once, or the uses a boon has left, and
-- firing is the use a Used expiry waits for (Chandra, the Firebrand's
-- 2011-09-22 ruling). A price (CR 116.2c) states no duration.
usesLeft :: GameState.GameState -> DelayedTrigger.DelayedTrigger -> Maybe Natural.Natural
usesLeft gs entry =
  let counted = case DelayedTrigger.kind entry of
        DelayedKind.Ordinary -> 1
        DelayedKind.Boon uses -> uses
        DelayedKind.Forced -> 1
   in case DelayedTrigger.expiry entry of
        Nothing -> Just counted
        Just (Expiry.WhenPaid _) -> Just counted
        Just stated -> if endsAt gs Used (DelayedTrigger.source entry) stated then Just counted else Nothing

-- CR 611.2a: end every stored row whose expiry ends at this moment.
sweep :: Moment -> GameState.GameState -> GameState.GameState
sweep moment gs = keepWhere (\source -> not . endsAt gs moment source) gs

-- CR 514.2. Engine.cleanupSecondAction runs this for a turn whose ENDING PHASE
-- was skipped too, since the turn still ends (CR 611.2a).
--
-- A delayed trigger whose duration ends here LAPSES instead of going
-- (TurnWindow.Lapsed): CR 514.2 ends it in the same action as the control
-- effects it may watch, so it still sees that action's events (Stolen Uniform's
-- ruling;
-- data/scenarios/stolen-uniform-unattaches-the-equipment-when-control-returns-at-cleanup.json).
dropAtCleanup :: GameState.GameState -> GameState.GameState
dropAtCleanup = dropAtCleanupIf True

-- `dropAtCleanup`, or for False one at which "until end of turn" and "this turn"
-- effects don't end, saddled (CR 702.171b) among them.
dropAtCleanupIf :: Bool -> GameState.GameState -> GameState.GameState
dropAtCleanupIf turnEffectsEnd gs =
  let swept = sweep (Cleanup turnEffectsEnd) gs
      -- The group Engine.cleanupSecondAction's bracket froze.
      ended = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      ending entry = Foldable.any (endsAt gs (Cleanup turnEffectsEnd) (DelayedTrigger.source entry)) (DelayedTrigger.expiry entry)
      -- Only an entry that could fire now: one waiting for a later turn's onset
      -- has nothing left to see, and goes as any other row does.
      lapse entry
        | not (ending entry) = Just entry
        | otherwise = case DelayedTrigger.window entry of
            TurnWindow.AnyTurn -> Just entry {DelayedTrigger.window = TurnWindow.Lapsed ended}
            TurnWindow.OnTurn n
              | n == TurnRegisters.turnNumber (GameState.turn gs) -> Just entry {DelayedTrigger.window = TurnWindow.Lapsed ended}
            TurnWindow.Lapsed _ -> Just entry
            _ -> Nothing
      kept = Seq.fromList (Maybe.mapMaybe lapse (Foldable.toList (StoredEffects.delayedTriggers (GameState.stored gs))))
   in -- Rule 702.171b's mark holds no Expiry, so traverseExpiries does not walk it.
      (if turnEffectsEnd then editExpiries (\source -> Just . passedOver gs source) else id)
        swept
          { GameState.objects = (if turnEffectsEnd then clearedSaddles else id) (GameState.objects swept),
            GameState.stored = (GameState.stored swept) {StoredEffects.delayedTriggers = kept}
          }

-- CR 611.2b: drop every While whose condition has stopped holding. The effect
-- is DELETED, not masked: one that has ended stays ended even if the condition
-- becomes true again. Reports whether it changed anything, so
-- Engine.settleForPriority knows to run again.
--
-- Run at every settle and after every action of a resolution, so a later
-- instruction reads the board the ended effect leaves
-- (data/scenarios/aerial-assault-counts-a-flyer-willbreaker-s-death-hands-back.json).
-- `resolution` is that instruction's resolving object, Nothing at a settle:
-- settleUnbegun begins its rows first. `moment` is the board's Settle
-- (PlayerEffect.settling), a parameter because that module imports this one.
sweepConditional :: (GameState.GameState -> Moment) -> Maybe ObjectId.ObjectId -> Game.Type.Game Bool
sweepConditional moment resolution = do
  swept <- State.gets (sweptConditional moment resolution)
  Foldable.for_ swept State.put
  pure (Maybe.isJust swept)

-- `sweepConditional`'s board, Nothing where nothing changed. Scanned before
-- rebuilding, so the usual no-op sweep rewrites nothing.
sweptConditional :: (GameState.GameState -> Moment) -> Maybe ObjectId.ObjectId -> GameState.GameState -> Maybe GameState.GameState
sweptConditional moment resolution before =
  let (moved, gs) = settleUnbegun resolution before
      now = moment gs
      moves (source, expiry) = endsAt gs now source expiry || released gs expiry /= expiry
      changed = moved || Foldable.any moves (sourcedExpiries gs) || Foldable.any (orphanedHostCopy gs) (StoredEffects.copyEffects (GameState.stored gs))
   in Monad.guard changed *> Just (dropOrphanedHostCopies (mapExpiries (released gs) (sweep now gs)))

-- CR 611.2b's third sentence: a "for as long as" duration that has yet to begin
-- (While.unbegun) waits off the board (Snapshots.unbegunRows), applying to
-- nothing, until a later instruction of its own `resolution` makes its condition
-- hold. A row whose resolution has left every stack is dropped, which is
-- hygiene: none can begin it. Each condition is read on the board without the
-- rows yet to begin, so none begins itself. True where a row moved.
--
-- data/scenarios/synthetic-captive-rite-gains-control-once-a-later-instruction-restores-its-condition.json
-- proves the wait and the beginning, and
-- data/scenarios/eriette-the-beguiler-takes-nothing-when-her-aura-leaves-before-the-trigger-resolves.json
-- the lapse.
--
-- Scanned before rebuilding, as sweptConditional is.
settleUnbegun :: Maybe ObjectId.ObjectId -> GameState.GameState -> (Bool, GameState.GameState)
settleUnbegun resolution gs =
  let parked = Snapshots.unbegunRows (GameState.snapshots gs)
      unbegunOf expiry = case expiry of
        Expiry.While w | Just r <- While.unbegun w -> Just (r, w)
        _ -> Nothing
      waiting = Maybe.isJust . unbegunOf
      bare = keepWhere (\_ -> not . waiting) gs
      holdsNow source expiry = case unbegunOf expiry of
        Just (_, w) -> conditionHolds (While.player w) source (While.condition w) bare
        Nothing -> False
      begin expiry = case expiry of
        Expiry.While w -> Expiry.While w {While.unbegun = Nothing}
        _ -> expiry
      ready source expiry = holdsNow source expiry && fmap fst (unbegunOf expiry) == resolution
      live expiry = case unbegunOf expiry of
        Just (r, _) -> Just r == resolution || Foldable.elem r (Game.allStacks gs)
        Nothing -> False
      onBoard = editExpiries (\source expiry -> if not (waiting expiry) || holdsNow source expiry then Just (begin expiry) else Nothing) gs
      fresh = onlyWhere (\source expiry -> waiting expiry && not (holdsNow source expiry)) gs
      (restored, waits) = case parked of
        Nothing -> (onBoard, fresh)
        Just board ->
          ( withRowsOf (mapExpiries begin (onlyWhere ready board)) onBoard,
            withRowsOf (onlyWhere (\source expiry -> live expiry && not (ready source expiry)) board) fresh
          )
      count = Foldable.length . sourcedExpiries
      kept = if count waits == 0 then Nothing else Just waits {GameState.snapshots = Game.blankSnapshots}
      arrived = Foldable.any (waiting . snd) (sourcedExpiries gs)
   in if not arrived && (Maybe.isNothing parked || fmap count parked == fmap count kept)
        then (False, gs)
        else (True, restored {GameState.snapshots = (GameState.snapshots restored) {Snapshots.unbegunRows = kept}})

-- `gs` holding only the rows `keep` names: every row without an expiry, and
-- every other stored row and play permission, dropped, with all mana.
--
-- Unprinted: a spend trigger (ManaUnit.spendTrigger) whose duration has not
-- begun would need its mana kept here.
onlyWhere :: (ObjectId.ObjectId -> Expiry.Expiry -> Bool) -> GameState.GameState -> GameState.GameState
onlyWhere keep gs =
  let row :: StoredKind.StoredKind r -> r -> Maybe r
      row kind r = case Const.getConst (rowExpiry (\stated expiry -> Const.Const [(StatedEffect.source stated, expiry)]) kind r) of
        [(source, expiry)] | keep source expiry -> Just r
        _ -> Nothing
      permission p = keep (ExilePlayPermission.source p) (ExilePlayPermission.expiry p)
   in gs
        { GameState.stored = Identity.runIdentity (Stored.traverseRows (\kind -> Identity.Identity . row kind) (GameState.stored gs)),
          GameState.objects = fmap (\o -> o {Object.playPermissions = filter permission (Object.playPermissions o)}) (GameState.objects gs),
          GameState.manaPool = Map.empty
        }

-- `into` with `from`'s stored rows after its own, and each of its objects with
-- the play permissions `from`'s object of that id holds: one that has since
-- left (CR 400.7) takes none along.
withRowsOf :: GameState.GameState -> GameState.GameState -> GameState.GameState
withRowsOf from into =
  let permissions oid o = o {Object.playPermissions = Object.playPermissions o <> foldMap Object.playPermissions (Map.lookup oid (GameState.objects from))}
   in into
        { GameState.stored = Stored.append (GameState.stored into) (GameState.stored from),
          GameState.objects = Map.mapWithKey permissions (GameState.objects into)
        }

-- CR 611.3b / 400.7: a static ability's copy row states no expiry, and ends when
-- its source is gone. Hygiene only, since Game.copyCovers already reads nothing
-- off a missing source, but Parun.Engine.Interchangeable reads every row's
-- timestamp.
orphanedHostCopy :: GameState.GameState -> ActiveCopy.ActiveCopy -> Bool
orphanedHostCopy gs row = case ActiveCopy.covers row of
  CopyCoverage.SourceHost _ -> Maybe.isNothing (Game.lookupObject (ActiveCopy.source row) gs)
  CopyCoverage.Attachment _ -> Maybe.isNothing (Game.lookupObject (ActiveCopy.source row) gs)
  CopyCoverage.These _ -> False

dropOrphanedHostCopies :: GameState.GameState -> GameState.GameState
dropOrphanedHostCopies gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = filter (not . orphanedHostCopy gs) (StoredEffects.copyEffects (GameState.stored gs))}}

-- CR 701.35a. Object.detainedUntil holds no Parun.Types.Expiry, so no other
-- sweep reaches it.
--
-- Scanned before rebuilding: this runs at every seat of every handoff.
clearedDetentions :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
clearedDetentions pid objects =
  if Foldable.any (Set.member pid . Object.detainedUntil) objects
    then Map.map (\o -> o {Object.detainedUntil = Set.delete pid (Object.detainedUntil o)}) objects
    else objects

-- CR 701.15a's duration, ended; a permanent two players goaded stays goaded by
-- the other (CR 701.15c). clearedDetentions' shape and reasons.
clearedGoads :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
clearedGoads pid objects =
  if Foldable.any (Set.member pid . Object.goadedBy) objects
    then Map.map (\o -> o {Object.goadedBy = Set.delete pid (Object.goadedBy o)}) objects
    else objects

-- CR 702.171b's first ending; the second is CR 400.7's new object, which needs
-- no sweep.
clearedSaddles :: Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
clearedSaddles objects =
  if Foldable.any (Set.member Designation.Saddled . Object.designations) objects
    then Map.map (\o -> o {Object.designations = Set.delete Designation.Saddled (Object.designations o)}) objects
    else objects

-- CR 611.2a. Takes the player EXPLICITLY rather than reading
-- TurnRegisters.activePlayer, because a departed player's durations last until
-- their turn WOULD have begun (CR 800.4m): Engine's turn handoff calls this at
-- every departed seat it passes, or under CR 805.4 as that seat's team begins a
-- turn.
dropAtTurnOf :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
dropAtTurnOf pid gs =
  let swept = sweep (TurnOf pid) gs
   in swept {GameState.objects = clearedGoads pid (clearedDetentions pid (GameState.objects swept))}

-- CR 611.2a: "during its controller's next turn" pinned to a seat as a declare
-- attackers step ends on a turn that is its window (`windowReached`). From here
-- the row is an ordinary DuringTurnOf, lasting the rest of this turn. A control
-- change before then moves the window, one after does not (Gideon,
-- Battle-Forged's 2015-06-22 ruling). A turn with no combat reaches no declare
-- attackers step, so endsAt asks `windowReached` itself as the turn ends.
--
-- The scenarios
-- data/scenarios/combat/cr-611-2a-wall-of-dust-follows-the-attacker-to-its-new-controller.json,
-- cr-611-2a-gideon-s-requirement-follows-a-creature-handed-over-before-combat.json,
-- cr-611-2a-a-skipped-combat-still-spends-wall-of-dust-s-window.json,
-- cr-611-2a-a-creature-taken-during-its-new-controller-s-turn-spends-that-turn-s-window.json and
-- cr-611-2a-a-window-spent-at-declare-attackers-stays-spent-after-a-later-control-change.json
-- prove it.
pinAfterDeclareAttackers :: GameState.GameState -> GameState.GameState
pinAfterDeclareAttackers gs =
  let pin expiry = case expiry of
        Expiry.DuringTurnOfControllerOf afterObjectTurn
          | windowReached gs afterObjectTurn,
            Just pid <- View.controllerOf (AfterObjectTurn.object afterObjectTurn) gs ->
              Expiry.DuringTurnOf (AfterTurn.MkAfterTurn (Just pid) (AfterObjectTurn.turn afterObjectTurn))
        _ -> expiry
   in mapExpiries pin gs

-- CR 611.2a / 500.8: a combat phase has been reached: it begins, or CR 500.11
-- skips it whole. A "during that combat phase" row naming it
-- (Turn.addedCombatPhase's count) becomes an "until end of combat" one (CR
-- 500.5a) where the phase begins and ends where it is skipped (Bumi, Unleashed's
-- 2025-10-02 ruling). A row naming more phases than are left is one whose phase
-- is gone, and ends with it.
--
-- Pinned as the phase BEGINS, not read live through it: an effect may add
-- another combat phase behind this one while it runs, which moves the count.
--
-- data/scenarios/combat/cr-500-8-only-land-creatures-attack-in-bumi-unleashed-s-added-combat-phase.json
-- proves the pin, and
-- cr-500-8-a-skipped-added-combat-phase-takes-bumi-unleashed-s-restriction-with-it.json
-- the skip.
--
-- A "during its controller's next combat phase" row is pinned the same way
-- where the phase begins on a turn of its object's controller now (CR 702.26d
-- keeps a phased-out object waiting), and waits where the phase is skipped
-- (Secret of Bloodbending's 2025-10-02 ruling):
-- sizzling-soloist-s-second-resolution-makes-its-target-attack-in-the-next-combat
-- proves the pin, and
-- sizzling-soloist-s-requirement-waits-past-a-combat-phase-false-peace-skips
-- the wait.
reachCombatPhase :: Bool -> GameState.GameState -> GameState.GameState
reachCombatPhase begins gs =
  let behind = Turn.combatPhasesIn (TurnRegisters.remaining (GameState.turn gs))
      reach _ expiry = case expiry of
        Expiry.DuringAddedCombatPhase named
          | named < behind -> Just expiry
          | named == behind && begins -> Just (Expiry.AtEndOf PhaseSelector.CombatPhase)
          | otherwise -> Nothing
        Expiry.DuringCombatPhaseOfControllerOf oid
          | begins,
            Set.member oid (GameState.battlefield gs),
            maybe False (Turn.isActive gs) (View.controllerOf oid gs) ->
              Just (Expiry.AtEndOf PhaseSelector.CombatPhase)
          | otherwise -> Just expiry
        _ -> Just expiry
   in editExpiries reach gs

-- CR 500.8: phases have been added, so every "during that combat phase" count is
-- renumbered to go on naming the phase it named
-- (cr-500-8-world-at-war-after-last-night-together-leaves-its-restriction-at-its-own-combat).
recountCombatPhases :: (Natural.Natural -> Natural.Natural) -> GameState.GameState -> GameState.GameState
recountCombatPhases recount =
  mapExpiries $ \expiry -> case expiry of
    Expiry.DuringAddedCombatPhase named -> Expiry.DuringAddedCombatPhase (recount named)
    _ -> expiry

-- A later turn whose active player controls the object now. Whether the creature
-- could legally attack does not matter (Gideon, Battle-Forged's 2015-06-22
-- ruling). A phased-out permanent is not under its controller's control (CR
-- 702.26d), so its window waits.
windowReached :: GameState.GameState -> AfterObjectTurn.AfterObjectTurn -> Bool
windowReached gs afterObjectTurn =
  let oid = AfterObjectTurn.object afterObjectTurn
   in TurnRegisters.turnNumber (GameState.turn gs) > AfterObjectTurn.turn afterObjectTurn
        && Set.member oid (GameState.battlefield gs)
        && maybe False (Turn.isActive gs) (View.controllerOf oid gs)

-- CR 611.2: every stored row that carries an expiry, walked once. The ONE place
-- that asks a row for its expiry. `edit` is handed each row's source and expiry
-- and answers the expiry the row keeps, or Nothing to end it.
--
-- Unspent mana loses only the delayed ability it carries (CR 603.7b,
-- ManaUnit.spendTrigger); the mana stays (CR 106.4;
-- the-unluckiest-planeswalker-s-mana-kept-past-the-turn-makes-no-gremlin).
traverseExpiries :: (Applicative f) => (ObjectId.ObjectId -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> GameState.GameState -> f GameState.GameState
traverseExpiries edit = traverseStated (edit . StatedEffect.source)

-- traverseExpiries, each row described rather than named by its source alone.
traverseStated :: (Applicative f) => (StatedEffect.StatedEffect -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> GameState.GameState -> f GameState.GameState
traverseStated edit gs =
  let permission oid p = fmap (fmap (\e -> p {ExilePlayPermission.expiry = e})) (edit (statedPermission p) {StatedEffect.objects = Set.singleton oid} (ExilePlayPermission.expiry p))
      -- Nearly every object has none, and is kept rather than copied.
      object oid o
        | Foldable.null (Object.playPermissions o) = pure o
        | otherwise = fmap (\kept -> o {Object.playPermissions = Maybe.catMaybes kept}) (traverse (permission oid) (Object.playPermissions o))
      spend trigger = case SpendTrigger.expiry trigger of
        Nothing -> pure (Just trigger)
        Just e -> fmap (fmap (\e' -> trigger {SpendTrigger.expiry = Just e'})) (edit (StatedEffect.of_ (SpendTrigger.source trigger)) e)
      unit u = maybe (pure u) (fmap (\kept -> u {ManaUnit.spendTrigger = kept}) . spend) (ManaUnit.spendTrigger u)
      pool = fmap Mana.MkMana . traverse unit . Mana.unwrap
      -- `traverseWithKey`, sharing a map in which no value holds a row.
      among holds edited rows = if Foldable.any holds rows then Map.traverseWithKey edited rows else pure rows
   in (\stored objects manaPool -> gs {GameState.stored = stored, GameState.objects = objects, GameState.manaPool = manaPool})
        <$> Stored.traverseRows (rowExpiry edit) (GameState.stored gs)
        <*> among (not . Foldable.null . Object.playPermissions) object (GameState.objects gs)
        <*> among (Foldable.any (Maybe.isJust . ManaUnit.spendTrigger) . Mana.unwrap) (const pool) (GameState.manaPool gs)

-- One stored row under traverseExpiries' edit. A delayed trigger stating no
-- duration (CR 603.7b) is kept. So is a pending queue's entry: each is drained
-- before the next priority window (the StoredEffects fields say where), so no
-- duration could end one first.
rowExpiry :: (Applicative f) => (StatedEffect.StatedEffect -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> StoredKind.StoredKind r -> r -> f (Maybe r)
rowExpiry edit kind row = case kind of
  StoredKind.Continuous -> withExpiry edit (\x -> (stamped (ContinuousEffect.source x) (ContinuousEffect.timestamp x)) {StatedEffect.objects = theseObjects (ContinuousEffect.affected x)}) ContinuousEffect.expiry (\x e -> x {ContinuousEffect.expiry = e}) row
  StoredKind.Copy -> withExpiry edit (\x -> (stamped (ActiveCopy.source x) (ActiveCopy.timestamp x)) {StatedEffect.objects = copied (ActiveCopy.covers x)}) ActiveCopy.expiry (\x e -> x {ActiveCopy.expiry = e}) row
  StoredKind.Replacement -> withExpiry edit (\x -> (stamped (ActiveReplacement.source x) (ActiveReplacement.timestamp x)) {StatedEffect.objects = foldMap (foldMap (foldMap Set.singleton . Recipient.objectOf)) (ActiveReplacement.slots x), StatedEffect.players = foldMap (foldMap (foldMap Set.singleton . Recipient.playerOf)) (ActiveReplacement.slots x)}) ActiveReplacement.expiry (\x e -> x {ActiveReplacement.expiry = e}) row
  StoredKind.PlayerEffect -> withExpiry edit (\x -> (stamped (ActivePlayerEffect.source x) (ActivePlayerEffect.timestamp x)) {StatedEffect.objects = Set.unions (ActivePlayerEffect.slots x), StatedEffect.players = reached (ActivePlayerEffect.controller x) (ActivePlayerEffect.scope x)}) ActivePlayerEffect.expiry (\x e -> x {ActivePlayerEffect.expiry = e}) row
  StoredKind.BlockRequirement -> withExpiry edit (\x -> (stamped (ActiveBlockRequirement.source x) (ActiveBlockRequirement.timestamp x)) {StatedEffect.objects = namedSide (ActiveBlockRequirement.blocker x) <> foldMap namedSide (ActiveBlockRequirement.attacker x)}) ActiveBlockRequirement.expiry (\x e -> x {ActiveBlockRequirement.expiry = e}) row
  StoredKind.AttackRequirement -> withExpiry edit (\x -> (stamped (ActiveAttackRequirement.source x) (ActiveAttackRequirement.timestamp x)) {StatedEffect.objects = namedSide (ActiveAttackRequirement.attacker x)}) ActiveAttackRequirement.expiry (\x e -> x {ActiveAttackRequirement.expiry = e}) row
  StoredKind.ObjectProhibition -> withExpiry edit (\x -> (stamped (ActiveObjectProhibition.source x) (ActiveObjectProhibition.timestamp x)) {StatedEffect.objects = namedSide (ActiveObjectProhibition.affected x)}) ActiveObjectProhibition.expiry (\x e -> x {ActiveObjectProhibition.expiry = e}) row
  StoredKind.AttackProhibition -> withExpiry edit (\x -> (stamped (ActiveAttackProhibition.source x) (ActiveAttackProhibition.timestamp x)) {StatedEffect.objects = namedSide (ActiveAttackProhibition.affected x)}) ActiveAttackProhibition.expiry (\x e -> x {ActiveAttackProhibition.expiry = e}) row
  StoredKind.Evasion -> withExpiry edit (\x -> stamped (ActiveEvasion.source x) (ActiveEvasion.timestamp x)) ActiveEvasion.expiry (\x e -> x {ActiveEvasion.expiry = e}) row
  StoredKind.RuleWaiver -> withExpiry edit (\x -> stamped (ActiveRuleWaiver.source x) (ActiveRuleWaiver.timestamp x)) ActiveRuleWaiver.expiry (\x e -> x {ActiveRuleWaiver.expiry = e}) row
  StoredKind.IgnoredAbility -> withExpiry edit (\x -> (StatedEffect.of_ (IgnoredAbility.source x)) {StatedEffect.players = Set.singleton (IgnoredAbility.player x)}) IgnoredAbility.expiry (\x e -> x {IgnoredAbility.expiry = e}) row
  StoredKind.LaterPayment -> withExpiry edit (\x -> (stamped (PreventionRider.source (ActiveLaterPayment.payoff x)) (ActiveLaterPayment.createdAt x)) {StatedEffect.players = Set.singleton (PreventionRider.controller (ActiveLaterPayment.payoff x))}) ActiveLaterPayment.expiry (\x e -> x {ActiveLaterPayment.expiry = e}) row
  StoredKind.CopyCast -> withExpiry edit (\x -> (statedPermission (ActiveCopyCast.permission x)) {StatedEffect.began = Just (ActiveCopyCast.timestamp x)}) (ExilePlayPermission.expiry . ActiveCopyCast.permission) (\x e -> x {ActiveCopyCast.permission = (ActiveCopyCast.permission x) {ExilePlayPermission.expiry = e}}) row
  StoredKind.DelayedTrigger -> case DelayedTrigger.expiry row of
    Nothing -> pure (Just row)
    Just e -> fmap (fmap (\e' -> row {DelayedTrigger.expiry = Just e'})) (edit (stamped (DelayedTrigger.source row) (DelayedTrigger.createdAt row)) {StatedEffect.objects = Set.fromList (Binding.referents (DelayedTrigger.bindings row))} e)
  StoredKind.PendingPreventionRider -> pure (Just row)
  StoredKind.PendingReplacementEffect -> pure (Just row)
  StoredKind.PendingSkipEffect -> pure (Just row)
  StoredKind.PendingEntryEffect -> pure (Just row)

withExpiry :: (Functor f) => (StatedEffect.StatedEffect -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> (r -> StatedEffect.StatedEffect) -> (r -> Expiry.Expiry) -> (r -> Expiry.Expiry -> r) -> r -> f (Maybe r)
withExpiry edit stated expiry set row = fmap (set row) <$> edit (stated row) (expiry row)

-- What rowExpiry says of a row: a timestamped one, a play permission, and the
-- objects and players each kind's scope names, none for a class of them (CR
-- 611.2c).
stamped :: ObjectId.ObjectId -> Timestamp.Timestamp -> StatedEffect.StatedEffect
stamped source timestamp = (StatedEffect.of_ source) {StatedEffect.began = Just timestamp}

statedPermission :: ExilePlayPermission.ExilePlayPermission -> StatedEffect.StatedEffect
statedPermission p =
  (StatedEffect.of_ (ExilePlayPermission.source p))
    { StatedEffect.resolution = ExilePlayPermission.resolution p,
      StatedEffect.players = Set.singleton (ExilePlayPermission.player p)
    }

theseObjects :: Affected.Affected -> Set.Set ObjectId.ObjectId
theseObjects affected = case affected of
  Affected.TheseObjects oids -> oids
  _ -> Set.empty

copied :: CopyCoverage.CopyCoverage -> Set.Set ObjectId.ObjectId
copied covers = case covers of
  CopyCoverage.These oids -> oids
  _ -> Set.empty

namedSide :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId -> Set.Set ObjectId.ObjectId
namedSide side = case side of
  RestrictedCreatures.Named oid -> Set.singleton oid
  RestrictedCreatures.Matching _ -> Set.empty

reached :: PlayerId.PlayerId -> AffectedPlayers.AffectedPlayers PlayerId.PlayerId -> Set.Set PlayerId.PlayerId
reached controller scope = case scope of
  AffectedPlayers.Named pid -> Set.singleton pid
  AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You) -> Set.singleton controller
  _ -> Set.empty

editExpiries :: (ObjectId.ObjectId -> Expiry.Expiry -> Maybe Expiry.Expiry) -> GameState.GameState -> GameState.GameState
editExpiries edit = Identity.runIdentity . traverseExpiries (\source -> Identity.Identity . edit source)

mapExpiries :: (Expiry.Expiry -> Expiry.Expiry) -> GameState.GameState -> GameState.GameState
mapExpiries f = editExpiries (const (Just . f))

keepWhere :: (ObjectId.ObjectId -> Expiry.Expiry -> Bool) -> GameState.GameState -> GameState.GameState
keepWhere survives = editExpiries (\source expiry -> if survives source expiry then Just expiry else Nothing)

-- CR 500.5. At the end of the last step of a stepped phase the caller calls this
-- twice, for the step and the phase.
--
-- EQUALITY on the selector, not containment (Parun.Engine.Turn.inWindow): an
-- "until end of combat" effect does NOT expire when the end of combat step ends
-- as a step (CR 500.5a, 511.2).
--
-- A player's control lasting the combat phase ends here too: GameState.control
-- holds no Expiry, so the sweep cannot see it. Scenario
-- secret-of-bloodbending-controls-an-opponent-for-their-next-combat-phase-only
-- proves the phase's own end, and
-- secret-of-bloodbending-s-control-ends-with-a-combat-phase-an-effect-ends CR
-- 725.2d's.
dropAtEndOf :: PhaseSelector.PhaseSelector -> GameState.GameState -> GameState.GameState
dropAtEndOf ending =
  (if ending == PhaseSelector.Step (Phase.Combat CombatStep.DeclareAttackers) then pinAfterDeclareAttackers else id)
    . (if ending == PhaseSelector.CombatPhase then endCombatControl else id)
    . sweep (EndOf ending)

-- CR 500.5: the rows of GameState.control that last a combat phase. A row
-- underneath survives and works again (CR 724.1a).
endCombatControl :: GameState.GameState -> GameState.GameState
endCombatControl gs =
  let outlives = (/= ControlDuration.UntilCombatEnds) . PlayerControl.duration
   in gs {GameState.control = Map.mapMaybe (NonEmpty.nonEmpty . NonEmpty.filter outlives) (GameState.control gs)}

-- CR 116.2c: every offer a payment could end right now, paired with the object
-- that stored it. Every carrier, through sourcedExpiries: one left out would
-- hold an effect that is offered to nobody and never ends.
paidExpiries :: GameState.GameState -> [(ObjectId.ObjectId, PaidExpiry.PaidExpiry)]
paidExpiries gs = do
  (source, Expiry.WhenPaid paid) <- sourcedExpiries gs
  pure (source, paid)

sourcedExpiries :: GameState.GameState -> [(ObjectId.ObjectId, Expiry.Expiry)]
sourcedExpiries = Const.getConst . traverseExpiries (\source expiry -> Const.Const [(source, expiry)])

untapStep :: Phase.Phase
untapStep = Phase.Beginning BeginningStep.Untap
