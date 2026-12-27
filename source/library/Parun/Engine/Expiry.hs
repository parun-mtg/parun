{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- CR 611.2: the life cycle of a stored effect's duration. The ONLY module that
-- may case on Parun.Types.Expiry -- the standing Parun.Engine.Resolve has over
-- Effect and Parun.Engine.Projection over Modification. It owns the
-- transformation from the PRINTED Duration to the STORED Expiry (`arm`) and
-- every sweep that ends one, over the carriers traverseExpiries names, which
-- share one expiry vocabulary and so share one sweep.
--
-- Carriers that hold no Expiry at all are swept here anyway: rule 701.35a fixes
-- a detain's duration, rule 701.15a a goad's and rule 702.171b a saddle's, so
-- each is a field on an object rather than a vocabulary of durations, and one
-- sweep alone reaches it. See clearedDetentions, clearedGoads and
-- clearedSaddles.
--
-- CR 800.4c is NOT asked here, and deliberately: a sweep that ends a
-- control-changing effect leaves the object reading as controlled by its CR
-- 110.2 default controller, and Parun.Engine.Departure.exileOrphanedByEndedControl
-- answers the rule off that board, after the action of a resolution
-- (Parun.Engine.Resolve.Common.observeAction) or at the next CR 117.5 settle,
-- the cleanup step's included (CR 514.3a).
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
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Designation as Designation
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
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepEdge as StepEdge
import qualified Parun.Types.StepOccurrence as StepOccurrence
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredKind as StoredKind
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.WaitingPeriod as WaitingPeriod
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit

-- CR 611.2: the moment a duration BEGINS. `controller` is the effect's
-- controller -- CR 109.5's "you" -- and `source` is the object the effect comes
-- from. Nothing means the duration never started, so per CR 611.2b the effect
-- does nothing and is never stored at all.
--
-- `targets` is the resolution's binding environment -- CR 601.2c's chosen
-- recipients, already filtered by CR 608.2b. Projected to the seats it names
-- (Binding.playersIn) it is what a CR 611.2b condition saying "that player" is
-- baked against, HERE and only here -- see the ForAsLongAs arm. It is also what
-- UntilEndOfNextTurnOf's reference is sampled from, which is why the whole
-- environment is passed rather than the seats alone: that arm may name a slot
-- holding an OBJECT. Empty for a caller with no resolution behind it, whose
-- durations name no slot.
--
-- `resolution` is the object whose resolution stores this, Nothing for a caller
-- with no resolution behind it, which reads as the source itself below
-- (`resolving`). It names a CR 116.2c offer
-- (PaidExpiry.resolution), and says which acquisition's choices a slot's object
-- is read under (CR 607.5), so an ability whose source has since become a copy of
-- something else still reads the choice its own pair made (CR 607.2d). Proved by
-- data/scenarios/copy/cr-607-5-a-grudgekeeper-ability-still-times-its-window-by-the-chosen-player-after-mirrorweave.json.
arm :: Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Duration.Duration -> GameState.GameState -> Maybe Expiry.Expiry
arm resolution targets controller source duration gs =
  let resolving = Maybe.fromMaybe source resolution
      reading = Game.readingAcquisition resolving source gs
   in case duration of
        Duration.UntilEndOfTurn -> Just Expiry.AtCleanup
        Duration.Indefinite -> Just Expiry.Never
        -- Alchemy's "perpetually": Never's lifetime under an arm a zone change can
        -- find (Parun.Engine.Event.Carry.perpetuate).
        Duration.Perpetual -> Just (Expiry.Perpetual (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)))
        -- CR 611.2a: ends as the seat's next turn begins, the seat sampled once
        -- through seatOf; a reference naming nobody stores nothing, as below.
        Duration.UntilNextTurnOf ref -> Expiry.AtTurnOf <$> seatOf reading source targets controller gs ref
        -- CR 611.2a: ends as the named step of that player's turn next begins. A
        -- duration armed during that very step outlives
        -- it: the step has already begun, so only a later beginning ends it. A
        -- reference naming several seats ends at the first of their turns to reach
        -- the step: "until the next end step" (Niko, Light of Hope) names every seat.
        --
        -- The controller of a bound object still in the game is NOT sampled: "its
        -- controller's next untap step" tracks the permanent and not its controller
        -- (Ajani Vengeant and Elvish Hunter's rulings). data/scenarios'
        -- orcish-farmer-follows-a-land-annexed-before-its-untap-step proves it. A
        -- reference naming nobody stores nothing, the arms below' reason.
        --
        -- CR 500.5: "until the end of your next upkeep" (Halfdane) ends as that
        -- step ENDS, in a later occurrence of it than the one current here,
        -- sampled here: armed during that very step, the step's own end is not
        -- its next one's, but an upkeep added later this turn (CR 500.9,
        -- Paradox Haze) is. data/scenarios'
        -- halfdane-s-copy-ends-with-an-additional-upkeep-in-the-same-turn
        -- proves it.
        --
        -- Unprinted: the end of a bound object's controller's step would need
        -- StepOfControllerOf to carry a StepOccurrence. Parun.EffectLintSpec's "no card
        -- ends a duration at the end of a bound object's controller's step"
        -- keeps it out of card data, so this arms nothing.
        Duration.UntilNextStepOf (NextStepOf.MkNextStepOf step ref edge) ->
          let endsAfter = case edge of
                StepEdge.Begins -> Nothing
                StepEdge.Ends -> Just (StepOccurrence.MkStepOccurrence (TurnRegisters.turnNumber (GameState.turn gs)) (Turn.phasesBegun (PhaseSelector.Step step) gs))
           in case (boundController targets gs ref, edge) of
                (Just oid, StepEdge.Begins) -> Just (Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf step oid))
                (Just _, StepEdge.Ends) -> Nothing
                (Nothing, _) -> (\seats -> Expiry.AtStepOf (StepOfSeats.MkStepOfSeats step seats endsAfter)) <$> seatsOf reading source targets controller gs ref
        -- CR 611.2a: "until the end of your next turn". Two samples, both taken here
        -- and neither ever rewritten: the controller (CR 109.5's "you", as above) and
        -- the turn this duration began on. endsAt ends it with the first turn of the
        -- controller's numbered ABOVE that one -- so a duration that began during
        -- their own turn survives that turn's end, which is the whole difference
        -- between this arm and the one above.
        Duration.UntilEndOfYourNextTurn ->
          Just (Expiry.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just controller) (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 611.2a: the arm above with no seat sampled, so the first turn
        -- numbered above this one ends it, whoever takes it (Peace Talks'
        -- 2004-10-04 ruling).
        Duration.UntilEndOfNextTurn ->
          Just (Expiry.AtEndOfTurnOf (AfterTurn.MkAfterTurn Nothing (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 611.2a: the arm above's window with the seat SAMPLED from a reference
        -- instead of taken from CR 109.5's "you". The turn number is sampled the same
        -- way and for the same reason, so the two arms share endsAt's reading
        -- whole and differ only in whose turn is counted.
        --
        -- Nothing where the reference names nobody, which is CR 611.2b's "the duration
        -- never started": a slot emptied by CR 608.2b holds no recipient, and an effect
        -- whose window cannot begin is not stored. Silent, deliberately -- the
        -- alternative is arming against some other seat.
        Duration.UntilEndOfNextTurnOf ref ->
          fmap
            (\pid -> Expiry.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just pid) (TurnRegisters.turnNumber (GameState.turn gs))))
            (seatOf reading source targets controller gs ref)
        -- CR 611.2a: the same seat and the same turn number as the arm above, under an
        -- arm that also states a BEGINNING. Sampled through seatOf for that arm's
        -- reasons, and Nothing where the reference names nobody for that arm's reason
        -- too -- a window that cannot begin stores nothing.
        --
        -- The controller of a bound object still in the game is NOT sampled: its
        -- seat is read live and pinned once its controller's declare attackers step
        -- has passed (pinAfterDeclareAttackers), so a control change before then
        -- moves the window (CR 611.2a).
        Duration.DuringNextOf (NextWindowOf.MkNextWindowOf window ref) -> case window of
          NextWindow.Turn -> case boundController targets gs ref of
            Just oid -> Just (Expiry.DuringTurnOfControllerOf (AfterObjectTurn.MkAfterObjectTurn oid (TurnRegisters.turnNumber (GameState.turn gs))))
            Nothing ->
              fmap
                (\pid -> Expiry.DuringTurnOf (AfterTurn.MkAfterTurn (Just pid) (TurnRegisters.turnNumber (GameState.turn gs))))
                (seatOf reading source targets controller gs ref)
          -- CR 502.3: the turn's seat, sampled the same way. No turn is sampled: no
          -- player receives priority during an untap step (CR 502.4), so nothing arms
          -- this inside the window it names, and the first of that player's untap
          -- steps to begin is the next one.
          NextWindow.UntapStep -> fmap Expiry.DuringUntapStepOf (seatOf reading source targets controller gs ref)
          -- CR 506.1: the bound object's controller, read live
          -- (docs/decisions/whose-combat-phase-its-controllers-next-combat-phase-is-after-a-control-change.md),
          -- with no turn sampled: reachCombatPhase pins the row as a combat
          -- phase BEGINS, so one under way as this arms is not its next
          -- (docs/decisions/whether-a-combat-phase-under-way-is-its-controllers-next.md).
          --
          -- Unprinted: a combat-phase window counted against a seat would need an
          -- expiry naming one. Parun.EffectLintSpec's "no card counts a combat-phase
          -- window against a seat" keeps it out of card data, so this arms nothing.
          NextWindow.CombatPhase -> fmap Expiry.DuringCombatPhaseOfControllerOf (boundController targets gs ref)
        -- CR 611.2a: the arm above's window with the seat taken from CR 109.5's "you",
        -- as UntilNextTurnOf's Relative You takes it. Never Nothing -- a controller is
        -- always a seat, so this window always begins.
        Duration.DuringYourNextTurn ->
          Just (Expiry.DuringTurnOf (AfterTurn.MkAfterTurn (Just controller) (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 611.2a / 500.7: the extra turn this resolution created, named by its
        -- creation stamp as Onset.FromThatExtraTurn names it (Turn.thatExtraTurn).
        -- Nothing where no such turn is pending: the window cannot begin, so per CR
        -- 611.2b's reading above nothing is stored.
        Duration.DuringThatExtraTurn -> fmap Expiry.DuringExtraTurn (Turn.thatExtraTurn source controller gs)
        -- CR 611.2a / 500.8: the combat phase this resolution added after the
        -- anchor, named by its place in the schedule (Turn.addedCombatPhase). Nothing
        -- where the anchor names no phase or no combat phase follows it: the window
        -- cannot begin, so nothing is stored.
        Duration.DuringThatCombatPhase anchor -> fmap Expiry.DuringAddedCombatPhase (Turn.addedCombatPhase anchor gs)
        -- BAKED, and stored baked: the condition outlives the resolution that stored
        -- it, and sweepConditional below re-reads it off the effect's
        -- SOURCE, whose bindings never held the resolution's slots. An InSlot left
        -- standing would answer Nothing there, Condition.holds would collapse that to
        -- False, and the effect would silently end at the first settle -- or, for an
        -- ability, never start at all, since the same unresolvable reference is read
        -- one line below.
        --
        -- CR 611.2b's third sentence: a condition false here may still begin during
        -- the rest of the resolution, so the row is stored as yet to begin
        -- (While.unbegun), and sweepConditional holds it off the board until a later
        -- instruction begins it. With no resolution behind it, nothing can.
        Duration.ForAsLongAs cond limit ->
          let baked = Condition.bakeBound targets cond
              -- CR 611.2b: ended while the spell or ability waited to resolve, and
              -- begun again before it did, so not during its resolution. Proved by
              -- data/scenarios/rubinia-soulsinger-untapped-and-retapped-in-response-keeps-only-the-second-creature.json.
              lapsed = (Map.lookup baked =<< Map.lookup resolving (Snapshots.waitingPeriods (GameState.snapshots gs))) == Just WaitingPeriod.Resumed
           in case (conditionHolds controller source baked gs, resolution) of
                (True, _) | lapsed -> Nothing
                (True, _) -> Just (Expiry.While (While.MkWhile controller baked Nothing limit))
                (False, Just _) -> Just (Expiry.While (While.MkWhile controller baked resolution limit))
                (False, Nothing) -> Nothing
        -- CR 500.5a / 511.2: "until end of combat" is the end of the combat PHASE, so
        -- the stored window is PhaseSelector.CombatPhase and never the end of combat
        -- step. Naming the phase is the whole of the arming: unlike UntilNextTurnOf
        -- there is nothing about the game to bake in, because every producer arms it
        -- during combat and the sweep ends the effect at the first combat phase whose
        -- end it sees.
        Duration.UntilEndOfCombat -> Just (Expiry.AtEndOf PhaseSelector.CombatPhase)
        -- CR 500.5a / 611.2a: UntilEndOfYourNextTurn's two samples, so the combat
        -- phase that ends it is one of the controller's LATER turns and never the
        -- current one's.
        Duration.UntilEndOfCombatOnYourNextTurn ->
          Just (Expiry.AtEndOfCombatOn (AfterTurn.MkAfterTurn (Just controller) (TurnRegisters.turnNumber (GameState.turn gs))))
        -- CR 116.2c: nothing about the game's clock is baked in, because no window of
        -- the turn ends this -- the PRICE is carried through unchanged so the offer
        -- below can quote it and the payment charge it. The SEAT is baked, as
        -- UntilNextTurnOf's is: for a Licid's "you" `controller` here is the resolving
        -- object's controller, stamped at the ability's creation (CR 602.2a, Resolve's
        -- effectController), which is exactly CR 109.5's "the player who activated the
        -- ability" -- and unlike that rule's static-ability sentence it must not follow
        -- the source's control afterwards. A payer naming nobody offers nothing.
        Duration.UntilPaid (UntilPaid.MkUntilPaid payer cost) ->
          fmap (\pid -> Expiry.WhenPaid (PaidExpiry.MkPaidExpiry pid cost resolving)) (seatOf reading source targets controller gs payer)
        -- CR 611.2a: nothing about the game's clock or a payment is baked in --
        -- Parun.Engine.PlayerEffect.spentByCast/spentByLandPlay/adaptIgnoringCounters
        -- are what end this early, matching the stored effect's own Filter against
        -- whatever was just cast, played or adapted, and a delayed trigger's own firing
        -- ends it (`firesOnce`). Those read only a player effect on
        -- PlayerEffect.castUse's or adaptUse's axes or a delayed trigger, so Parun.EffectLintSpec refuses the duration on every
        -- other carrier and axis.
        Duration.UntilUsed slot -> Just (Expiry.WhenUsed slot)
        -- CR 611.2a: the seat CR 109.5 reads a cast's criterion from is baked, as
        -- UntilPaid's is, and so is any seat the criterion names by slot
        -- (Parun.Engine.Filter.bakeBound), since the sweep has no resolution to read
        -- one off. Parun.Engine.Resolve.Arms.Damage's TurnFaceDown arm and
        -- Parun.Engine.Cast's CR 601.2i event sweep the moments that end it, and
        -- Parun.Engine.Resolve.Common.recordExiledWith sweeps a source's exile.
        Duration.UntilEvent event ->
          Just
            ( Expiry.OnEvent
                ( EventExpiry.MkEventExpiry controller $ case event of
                    DurationEvent.SourceTurnedFaceDown -> event
                    DurationEvent.Planeswalked _ -> event
                    DurationEvent.SourceExiledCard -> event
                    DurationEvent.SourceLeftBattlefield -> event
                    DurationEvent.SpellCast criterion -> DurationEvent.SpellCast (Filter.bakeBound (Binding.playersIn targets) Map.empty Map.empty (const Nothing) criterion)
                    -- CR 400.7: the object the slot bound, named outright. Left
                    -- standing where the slot is unbound -- the card never arrived,
                    -- so no cast of it can end the effect.
                    DurationEvent.BoundCardCast slot -> maybe event DurationEvent.CardCast (Map.lookup slot (Binding.objectsIn targets))
                    DurationEvent.CardCast _ -> event
                )
            )

-- CR 611.2b: does a "for as long as" duration's condition hold now, read as
-- `you` off the effect's source? The ONE reading arm, every sweep and
-- Parun.Engine.WaitingPeriod share.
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

-- The ONE seat a Duration.UntilNextTurnOf, UntilEndOfNextTurnOf or
-- DuringNextOf reference names, sampled as the window begins. One stored row
-- names one turn, so a reference naming several seats arms nothing; no printing
-- states such a window (Scryfall o:"each opponent's next turn", o:"opponents'
-- next turns", 2026-09-25, no hit).
--
-- Parun.Engine.Players' reading over the resolution's slots, CR 608.2h's last
-- known information answering a controller or owner. A controller is
-- Projection.controllerAsMoved's, the read every other player reference of the
-- resolution of `source` makes, so an effect and its window name one seat.
-- Unprinted: a window counted against the last controller of a card its own
-- effect moved, the one board telling that from controllerWithLastKnown.
--
-- Not cut to the controller's range: a window names a turn and affects nobody,
-- which is what CR 801.10 cuts.
--
-- Candidate names nobody here: it is the member a per-player fold has reached,
-- and the one fold that states such a window substitutes the member as Specific
-- before arming (perSeat).
seatOf :: (ObjectId.ObjectId -> Acquisition.Acquisition) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId
seatOf acquisition source targets controller gs ref = case fmap Set.toList (seatsOf acquisition source targets controller gs ref) of
  Just [pid] -> Just pid
  _ -> Nothing

-- Every seat a reference names, sampled as the window begins: seatOf's reading
-- without its cut to one. Nothing where it names nobody, CR 611.2b's "the
-- duration never started".
seatsOf :: (ObjectId.ObjectId -> Acquisition.Acquisition) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe (Set.Set PlayerId.PlayerId)
seatsOf acquisition source targets controller gs ref =
  let given = Players.resolution (\x -> Projection.controllerAsMoved source x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) acquisition targets (Just controller) controller gs
   in case Players.named given {Players.reaches = const True} gs ref of
        Just pids@(_ : _) -> Just (Set.fromList pids)
        _ -> Nothing

-- CR 611.2a: "each opponent can't cast instant or sorcery spells during THAT
-- PLAYER's next turn" (Sphinx's Decree) -- a window whose seat is the member a
-- per-player fold has reached, so one resolution states one window per member.
-- Just the duration with that member baked in as PlayerRef.Specific, for a
-- duration naming the fold's Candidate; Nothing for every other duration, whose
-- window is the same for every member. Parun.Engine.Resolve.Effect's
-- Effect.AffectPlayers arm is the fold.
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
  Duration.UntilUsed _ -> Nothing
  Duration.UntilEvent _ -> Nothing

-- Does a stored effect under this duration FOLLOW its objects across a zone
-- change? CR 400.7's default is no -- the object that arrives is a new object
-- with no memory of the old one -- and Alchemy's "perpetually" is the one
-- duration that says otherwise. Parun.Engine.Event.Carry.perpetuate cannot ask
-- the question itself: this module is the only one that may case on
-- Parun.Types.Expiry.
--
-- Never answers False, which is the whole reason Perpetual is a separate arm:
-- the two share a lifetime and differ here.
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

-- CR 611.2a: has this duration's window BEGUN? Every arm but DuringTurnOf,
-- DuringUntapStepOf, DuringExtraTurn and the two combat-phase windows states
-- only an end, so the answer for them is True from the moment the effect is
-- stored and a sweep is the whole of their life cycle. Those five name a turn,
-- step or phase that has not started yet, and a reader that asks only whether the row
-- was swept applies it early.
--
-- The reading is dropAtCleanup's, one turn shifted: the window is the first turn
-- of the named player numbered ABOVE the one the duration began on, so it is
-- open exactly while that player is active on such a turn. The row is dropped as
-- that turn ends (endsAt's `turnEnding`), so no LATER turn of theirs can be
-- mistaken for it and the bound needs no upper half.
--
-- Asked by Parun.Engine.CombatRestriction, Parun.Engine.AttackRequirement,
-- Parun.Engine.Cast.permitsPlayUnderPermission, Parun.Engine.PlayerEffect.applying,
-- Parun.Engine.Replacement.collect and Parun.Engine.RestrictedCreatures.prohibited;
-- Parun.EffectLintSpec's windowOffends keeps a window off every other carrier.
begun :: GameState.GameState -> Expiry.Expiry -> Bool
begun gs expiry = case expiry of
  Expiry.DuringTurnOf afterTurn ->
    Foldable.all (Turn.isActive gs) (AfterTurn.player afterTurn)
      && TurnRegisters.turnNumber (GameState.turn gs) > AfterTurn.turn afterTurn
  -- CR 502.3: open while that player's untap step is under way. A skipped untap
  -- step (CR 500.11) never is, so the window waits for the next one that runs.
  Expiry.DuringUntapStepOf pid -> Turn.isActive gs pid && TurnRegisters.phase (GameState.turn gs) == untapStep
  -- Read live until pinned: open on a turn that is its window.
  Expiry.DuringTurnOfControllerOf afterObjectTurn -> windowReached gs afterObjectTurn
  -- CR 500.7: open exactly while the extra turn it names is the one under way.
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
  Expiry.WhenUsed _ -> True
  Expiry.OnEvent _ -> True

-- CR 611.2b: is this a "for as long as" duration armed false, which only a
-- later instruction of its resolution can begin (settleUnbegun)? Asked by
-- Parun.Engine.Resolve.Common's CR 608.2d offers.
unbegun :: Expiry.Expiry -> Bool
unbegun expiry = case expiry of
  Expiry.While w -> Maybe.isJust (While.unbegun w)
  _ -> False

-- CR 601.3: may this player use this object's exile permission right now? It
-- names them, its duration's window has begun (`begun`), and its own condition
-- holds -- Hama, the Bloodbender's "during your turn", read live against the
-- permission's source as sweepConditional reads a duration's. The one question
-- Parun.Engine.Cast.permitsPlayUnderPermission and Parun.Engine.Cost's exile arm share,
-- so a cast allowed by some other permission outside this one's window is never
-- priced by it.
permissionOpen :: PlayerId.PlayerId -> ExilePlayPermission.ExilePlayPermission -> GameState.GameState -> Bool
permissionOpen pid permission gs =
  let source = ExilePlayPermission.source permission
   in ExilePlayPermission.player permission == pid
        && begun gs (ExilePlayPermission.expiry permission)
        && Foldable.all
          (Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just pid) source) gs source)
          (ExilePlayPermission.condition permission)

-- CR 601.3: the permissions `oid` holds that `pid` may use right now
-- (permissionOpen), oldest first. Several where several grants reached the card
-- (#5294); a play is made under one, Parun.Engine.Cast.chooseHeldPermission's
-- answer, and a reader asking for one permission's terms reads the head of a
-- board narrowed to it (Parun.Engine.Cast.underHeld).
openPermissions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ExilePlayPermission.ExilePlayPermission]
openPermissions pid oid gs = filter (\permission -> permissionOpen pid permission gs) (foldMap Object.playPermissions (Game.lookupObject oid gs))

-- CR 611.2: a moment at which a stored duration can end. Each sweep below names
-- its moment, and endsAt alone says which expiries end there.
data Moment
  = -- | CR 514.2: the cleanup step.
    Cleanup
  | -- | CR 500.1 / 611.2a: the turn ends, after its last step.
    TurnEnded
  | -- | CR 611.2a / 800.4m: this seat's turn begins, or would have.
    TurnOf PlayerId.PlayerId
  | -- | CR 611.2a: this step of this player's turn begins.
    StepOf StepBegan.StepBegan
  | -- | CR 500.5: this step or phase ends.
    EndOf PhaseSelector.PhaseSelector
  | -- | CR 611.2b / 704.3: a settle re-reads every "for as long as" condition.
    Settle
  | -- | CR 116.2c: the pay-to-end price this resolution's effects state was paid.
    -- Ends ALL of them: the printed sentence is the rule's grain, and Gliding
    -- Licid's one sentence stores four.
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
  deriving (Eq, Show)

-- CR 611.2: does the expiry a row from `source` stores end at this moment? The
-- ONE test every sweep and every early ending asks.
endsAt :: GameState.GameState -> Moment -> ObjectId.ObjectId -> Expiry.Expiry -> Bool
endsAt gs moment source expiry =
  let departedTurnOf p = moment == TurnOf p && Foldable.notElem p (Game.stillPlaying gs)
      -- CR 500.1 / 725.1f: the turn ends. At its cleanup step, except that a turn
      -- whose phases are reversed (Topsy Turvy) takes that step second, so its
      -- cleanup step ends it only when nothing but cleanup steps is left
      -- (Turn.jumpToCleanup); otherwise Engine.takeNextTurn's TurnEnded does,
      -- after its last step. A CR 514.3a cleanup step added later finds the row
      -- gone.
      turnEnding =
        moment == TurnEnded
          || ( moment == Cleanup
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
        Expiry.AtCleanup -> moment == Cleanup
        -- CR 611.2a: lasts until the end of the game, and so does Alchemy's
        -- "perpetually".
        Expiry.Never -> False
        Expiry.Perpetual _ -> False
        -- CR 514.2: a stated "until end of turn" ends it at cleanup as well,
        -- AtCleanup's moment.
        Expiry.While (While.MkWhile you cond Nothing limit) ->
          (moment == Settle && not (conditionHolds you source cond gs))
            || (moment == Cleanup && limit == WhileLimit.UntilEndOfTurn)
        -- CR 611.2b: not yet begun, so nothing ends it; sweepConditional begins it
        -- or holds it off the board.
        Expiry.While (While.MkWhile _ _ (Just _) _) -> False
        Expiry.AtTurnOf p -> moment == TurnOf p
        -- CR 800.4m's "a specific point in that turn": a departed player's step
        -- never begins, so the duration ends where that turn would have, unless
        -- another named seat's step still can.
        --
        -- CR 500.5: one with an end edge ends as the step ends in a seat's turn,
        -- in a later occurrence of it than the one it began in: a later turn, or
        -- the same turn with the step begun more times (CR 500.9). A skipped step
        -- is proceeded past as though it didn't exist (CR 500.11), so it waits
        -- for a later one.
        Expiry.AtStepOf (StepOfSeats.MkStepOfSeats step seats endsAfter) ->
          ( case endsAfter of
              Nothing -> Foldable.any (\pid -> moment == StepOf (StepBegan.MkStepBegan step pid)) seats
              Just began ->
                moment == EndOf (PhaseSelector.Step step)
                  && Foldable.any (Turn.isActive gs) seats
                  && StepOccurrence.MkStepOccurrence (TurnRegisters.turnNumber (GameState.turn gs)) (Turn.phasesBegun (PhaseSelector.Step step) gs) > began
          )
            || (Foldable.any departedTurnOf seats && not (Foldable.any (\x -> Foldable.elem x (Game.stillPlaying gs)) seats))
        -- Read live, so the step of the object's controller then. A phased-out
        -- permanent is not under its controller's control (CR 702.26d), so its step
        -- waits, windowReached's guard. Dropped as hygiene once its object is gone,
        -- DuringTurnOfControllerOf's reason.
        Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf step oid) ->
          (moment == Cleanup && Maybe.isNothing (Game.lookupObject oid gs))
            || ( Set.member oid (GameState.battlefield gs)
                   && Foldable.any (\pid -> moment == StepOf (StepBegan.MkStepBegan step pid)) (View.controllerOf oid gs)
               )
        -- CR 611.2a: "until the end of your next turn" ends as that turn ends
        -- (`turnEnding`), one NAMED turn later (see Parun.Types.AfterTurn), so
        -- the turn the duration began on is not its next turn: at its cleanup
        -- step (CR 514.2) when that is its last, and after its last step when
        -- Topsy Turvy has put the cleanup step early
        -- (docs/decisions/when-a-duration-until-the-end-of-a-turn-whose-phases-are-reversed-ends.md).
        -- CR 800.4m ends it where a departed player's next turn would have
        -- begun, since that turn never ends.
        Expiry.AtEndOfTurnOf afterTurn -> namedTurnEnds afterTurn
        -- CR 611.2a / 500.1: "during that player's next turn" lasts the whole turn,
        -- so it ends where the arm above ends. Its BEGINNING is `begun`'s half: a row
        -- swept before it began is one whose turn came and went. A departed player's
        -- window never begins either, so CR 800.4m ends it at the same moment.
        Expiry.DuringTurnOf afterTurn -> namedTurnEnds afterTurn
        -- CR 500.5: ended as the untap step it names ends; a departed player's never
        -- begins (CR 800.4m).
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
        -- CR 611.2a / 500.7: named by a turn rather than a seat, and kept while the
        -- turn it names is pending, so the end of that turn -- popped as it began --
        -- ends it, as does the first turn to end after CR 800.4k spent it unbegun.
        -- Hygiene: `begun` alone decides whether the row applies.
        Expiry.DuringExtraTurn stamp ->
          turnEnding && not (Foldable.any ((== stamp) . ExtraTurn.createdAt) (GameState.extraTurns gs))
        -- CR 611.2a / 500.8: reachCombatPhase ends or pins it as its phase is
        -- reached, so only a row whose phase the turn never reached (CR 725.1d) is
        -- left for the cleanup. Hygiene: `begun` never applies the row.
        Expiry.DuringAddedCombatPhase _ -> moment == Cleanup
        -- CR 506.1: reachCombatPhase pins it as its phase begins, and nothing ends
        -- it before then. Hygiene: dropped once its object is gone,
        -- DuringTurnOfControllerOf's reason.
        Expiry.DuringCombatPhaseOfControllerOf oid -> moment == Cleanup && Maybe.isNothing (Game.lookupObject oid gs)
        -- CR 500.5a: EQUALITY on the selector -- dropAtEndOf says why.
        Expiry.AtEndOf window -> moment == EndOf window
        -- CR 500.5 / 500.5a: the first combat phase of that turn to end ends
        -- it, so an added phase after it (CR 500.8) finds nothing. A turn with
        -- no combat phase takes it as the turn ends:
        -- docs/decisions/what-ends-a-duration-until-combat-on-your-next-turn-when-it-has-no-combat-phase.md.
        Expiry.AtEndOfCombatOn afterTurn ->
          namedTurn (moment == EndOf PhaseSelector.CombatPhase) afterTurn || namedTurnEnds afterTurn
        -- CR 116.2c: only a payment ends this, and CR 800.4m does not reach it -- the
        -- offer goes with the departed player's objects.
        Expiry.WhenPaid paid -> moment == PaidFor (PaidExpiry.resolution paid)
        -- CR 611.2a: ended by its use (Parun.Engine.PlayerEffect.spentGrants, or a
        -- delayed trigger's firing, `firesOnce`), and at cleanup, since every printed
        -- producer also says "this turn".
        Expiry.WhenUsed _ -> moment == Used || moment == Cleanup
        -- CR 611.2a / 701.27b: ended by its source turning face down. A source that
        -- has left the game's objects (CR 400.7) can never turn face down, so the row
        -- is dropped at the next settle instead: it covers only that old id, but
        -- Parun.Engine.Interchangeable still reads every row's timestamp.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ DurationEvent.SourceTurnedFaceDown) ->
          moment == TurnedFaceDown source || (moment == Settle && Maybe.isNothing (Game.lookupObject source gs))
        -- CR 611.2a / 601.2i: ended by a cast its criterion matches, read off the
        -- spell from the baked seat. Not by its source leaving: the effect is a
        -- resolved one, which outlives it.
        Expiry.OnEvent (EventExpiry.MkEventExpiry you (DurationEvent.SpellCast criterion)) -> case moment of
          Cast _ spell -> Filter.matches (Projection.sourceContext gs (Just you) source) (Projection.viewOfObject spell gs) criterion
          _ -> False
        -- CR 901.11: ended by any player's planeswalk, or by one away from a plane
        -- (Chaotic Aether's ruling: walking away from a phenomenon does not end it),
        -- which Parun.Engine.Planechase.encounterTop sweeps. Not by its source
        -- leaving: the effect is a resolved one, which outlives it (Chaotic Aether
        -- leaves by a planeswalk that does not end its effect).
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ (DurationEvent.Planeswalked wanted)) -> case moment of
          Planeswalked walked -> case wanted of
            PlaneswalkedFrom.AnyCard -> True
            PlaneswalkedFrom.APlane -> walked == PlaneswalkedFrom.APlane
          _ -> False
        -- CR 607.2a / 109.5: ended by its own source exiling a card for the same
        -- player, "until YOU exile another card". Not by its source
        -- leaving (Furious Rise's 2020-06-23 ruling): the row names the old id, which
        -- CR 400.7 means a later object's exile can't end.
        Expiry.OnEvent (EventExpiry.MkEventExpiry you DurationEvent.SourceExiledCard) -> moment == ExiledWith source (Just you)
        -- CR 702.26d: a phased-out source has not left. One that left before the row
        -- was armed ends it at the first settle, so the effect does nothing:
        -- Squidnapper's 2019-11-12 ruling on this duration (Oubliette's 2020-08-07,
        -- Out of Time's 2021-06-18 and The Moment's 2023-10-13 agree).
        -- CR 601.2i / 400.7: ended by a cast of the very object the slot bound, so a
        -- card that left that zone first and was cast as a new object never ends it.
        -- Not by its source leaving, SpellCast's reason. An unbaked slot named
        -- nothing, so nothing ends it.
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ (DurationEvent.CardCast card)) -> case moment of
          Cast former _ -> former == card
          _ -> False
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ (DurationEvent.BoundCardCast _)) -> False
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ DurationEvent.SourceLeftBattlefield) ->
          moment == Settle && Set.notMember source (GameState.battlefield gs) && Map.notMember source (GameState.phasedOut gs)

-- CR 603.7b: does a delayed trigger from `source` under this stated duration
-- trigger only once? With none it does, and firing is the use a Used expiry
-- waits for, so Chandra, the Firebrand's "when you next cast ... this turn"
-- fires once (its 2011-09-22 ruling: "the next instant or sorcery spell you
-- cast that turn") and lapses at cleanup unfired. A price states no duration, so
-- CR 116.2c's offer leaves the one shot alone and goes as it fires: "unless they
-- pay {1} before that draw step" (Nafs Asp).
firesOnce :: GameState.GameState -> ObjectId.ObjectId -> Maybe Expiry.Expiry -> Bool
firesOnce gs source expiry = case expiry of
  Nothing -> True
  Just (Expiry.WhenPaid _) -> True
  Just stated -> endsAt gs Used source stated

-- CR 611.2a: end every stored row whose expiry ends at this moment.
-- Delete-and-recompute (design.md 2.5): dropping the stored entry makes the next
-- projection revert -- nothing is explicitly undone.
sweep :: Moment -> GameState.GameState -> GameState.GameState
sweep moment gs = keepWhere (\source -> not . endsAt gs moment source) gs

-- CR 514.2: "until end of turn" and "this turn" effects end during the cleanup
-- step.
--
-- A turn whose ENDING PHASE was skipped never reaches the cleanup step's
-- turn-based actions, and Engine.cleanupSecondAction runs this there anyway: CR
-- 611.2a ends the duration when the turn ends, whether or not the step that
-- normally sweeps it happened.
--
-- CR 116.2d's ignores are among the rows swept: every printed one says until
-- end of turn, so Leonin Arbiter stops the next turn's searches again, with
-- nothing to reinstate.
--
-- A delayed trigger whose duration ends here LAPSES instead of going
-- (TurnWindow.Lapsed): CR 514.2 ends it in the same action as the control
-- effects it may watch, so it still sees that action's events
-- (Stolen Uniform's ruling: it triggers "whether it's because the 'until end
-- of turn' duration ended"). Proved by
-- data/scenarios/stolen-uniform-unattaches-the-equipment-when-control-returns-at-cleanup.json.
dropAtCleanup :: GameState.GameState -> GameState.GameState
dropAtCleanup gs =
  let swept = sweep Cleanup gs
      -- The group Engine.cleanupSecondAction's bracket froze.
      ended = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      ending entry = Foldable.any (endsAt gs Cleanup (DelayedTrigger.source entry)) (DelayedTrigger.expiry entry)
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
      swept
        { GameState.objects = clearedSaddles (GameState.objects swept),
          GameState.stored = (GameState.stored swept) {StoredEffects.delayedTriggers = kept}
        }

-- CR 611.2b: drop every While whose condition has stopped holding. The effect
-- is DELETED, not masked: the duration is one continuous period, so an effect
-- that has ended stays ended even if the condition becomes true again, during
-- its own resolution too: CR 611.2b lets a duration begin again only where it
-- ended before the effect first applied (settleUnbegun). Reports whether it
-- changed anything, so Engine.settleForPriority knows to run again.
--
-- Run at every settle and after every action of a resolution
-- (Parun.Engine.Resolve.Common.observeAction), so a later instruction reads
-- the board the ended effect leaves.
-- data/scenarios/aerial-assault-counts-a-flyer-willbreaker-s-death-hands-back.json
-- proves it. `resolution` is that instruction's resolving object, Nothing at a
-- settle: settleUnbegun begins its rows first.
--
-- `changed` is a scan over sourcedExpiries rather than a compare of rebuilt
-- carriers, and the board is Nothing when nothing changed, so a no-op sweep
-- -- the usual one, since this runs at every settle -- rewrites nothing.
sweepConditional :: Maybe ObjectId.ObjectId -> Game.Type.Game Bool
sweepConditional resolution = do
  swept <- State.gets (sweptConditional resolution)
  Foldable.for_ swept State.put
  pure (Maybe.isJust swept)

-- `sweepConditional`'s board, Nothing where nothing changed: also what
-- Parun.Engine.Cost.lifeOrderObservable foresees of a payment.
sweptConditional :: Maybe ObjectId.ObjectId -> GameState.GameState -> Maybe GameState.GameState
sweptConditional resolution before =
  let (moved, gs) = settleUnbegun resolution before
      changed = moved || Foldable.any (uncurry (endsAt gs Settle)) (sourcedExpiries gs) || Foldable.any (orphanedHostCopy gs) (StoredEffects.copyEffects (GameState.stored gs))
   in Monad.guard changed *> Just (dropOrphanedHostCopies (sweep Settle gs))

-- CR 611.2b's third sentence: a "for as long as" duration that has yet to
-- begin (While.unbegun) begins where its condition holds, and otherwise waits
-- off the board (Snapshots.unbegunRows), applying to nothing, until a later
-- instruction of its own `resolution` makes the condition hold. A row whose
-- resolution has left every stack waits no longer: the effect does nothing.
-- Each condition is read on the board without the rows yet to begin, so none
-- begins itself. True where a row moved.
--
-- data/scenarios/synthetic-captive-rite-gains-control-once-a-later-instruction-restores-its-condition.json
-- proves the wait and the beginning, and
-- data/scenarios/eriette-the-beguiler-takes-nothing-when-her-aura-leaves-before-the-trigger-resolves.json
-- the lapse. Dropping a lapsed row is hygiene: none can begin it.
--
-- Scanned before rebuilding, sweepConditional's reason: with no row yet to
-- begin on the board or off it, nothing past the scan is read.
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
      row kind r = case Const.getConst (rowExpiry (\source expiry -> Const.Const [(source, expiry)]) kind r) of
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

-- CR 611.3b / 400.7: a static ability's copy row (CopyCoverage.SourceHost, or an
-- Attachment carved off one)
-- states no expiry, and ends when its source is gone: the object that left is
-- no more, and whatever it became is a new one. Hygiene only, since
-- Game.copyCovers already reads nothing off a missing source, but
-- Parun.Engine.Interchangeable reads every row's timestamp.
orphanedHostCopy :: GameState.GameState -> ActiveCopy.ActiveCopy -> Bool
orphanedHostCopy gs row = case ActiveCopy.covers row of
  CopyCoverage.SourceHost _ -> Maybe.isNothing (Game.lookupObject (ActiveCopy.source row) gs)
  CopyCoverage.Attachment _ -> Maybe.isNothing (Game.lookupObject (ActiveCopy.source row) gs)
  CopyCoverage.These _ -> False

dropOrphanedHostCopies :: GameState.GameState -> GameState.GameState
dropOrphanedHostCopies gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = filter (not . orphanedHostCopy gs) (StoredEffects.copyEffects (GameState.stored gs))}}

-- CR 701.35a's duration, ended: a detain lasts "until the next turn of the
-- controller of that spell or ability", which is dropAtTurnOf's own moment, so
-- that seat is dropped from every permanent detained until it. CLEARED rather
-- than dropped: the carrier is a field on an object that stays.
--
-- Rule 701.35a fixes the duration, so Object.detainedUntil holds no
-- Parun.Types.Expiry, remembers only whose turn ends it, and this sweep is the
-- only one that can reach it. A permanent detained by two players loses one
-- seat here and stays detained by the other.
--
-- Scanned before rebuilding: almost every board has nothing detained, and this
-- runs at every seat of every handoff.
clearedDetentions :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
clearedDetentions pid objects =
  if Foldable.any (Set.member pid . Object.detainedUntil) objects
    then Map.map (\o -> o {Object.detainedUntil = Set.delete pid (Object.detainedUntil o)}) objects
    else objects

-- CR 701.15a's duration, ended: a goad lasts "until the next turn of the
-- controller of that spell or ability", which is dropAtTurnOf's own moment, so
-- that seat is dropped from every permanent goaded by it. clearedDetentions'
-- shape and every one of its reasons, down to the scan before the rebuild -- CR
-- 701.15c is why a permanent two players goaded loses one seat here and stays
-- goaded by the other.
clearedGoads :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
clearedGoads pid objects =
  if Foldable.any (Set.member pid . Object.goadedBy) objects
    then Map.map (\o -> o {Object.goadedBy = Set.delete pid (Object.goadedBy o)}) objects
    else objects

-- CR 702.171b's second ending: saddled lasts "until the end of the turn or it
-- leaves the battlefield", and this is the first of those -- the second is CR
-- 400.7's new object, which needs no sweep. The only designation with a clock;
-- see Parun.Types.Designation. clearedGoads' shape, without its seat: rule
-- 702.171b's mark names no player.
clearedSaddles :: Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
clearedSaddles objects =
  if Foldable.any (Set.member Designation.Saddled . Object.designations) objects
    then Map.map (\o -> o {Object.designations = Set.delete Designation.Saddled (Object.designations o)}) objects
    else objects

-- CR 611.2a: a duration a spell or ability states lasts as long as it says, so
-- an until-your-next-turn duration ends as that player's turn begins.
--
-- Takes the player EXPLICITLY rather than reading TurnRegisters.activePlayer,
-- because CR 800.4m needs this to fire for a seat whose turn does not begin: a
-- departed player's durations last until their turn WOULD have begun. Engine's
-- turn handoff walks the seating order and calls this at every departed seat it
-- passes, or under CR 805.4 as that seat's team begins a turn.
--
-- Dropping at the handoff is observably identical to dropping "as the turn
-- begins": CR 500.12, CR 502.4 and CR 704.3 leave nothing that could observe
-- the difference. The first observation point is the upkeep step (CR 503.1).
dropAtTurnOf :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
dropAtTurnOf pid gs =
  let swept = sweep (TurnOf pid) gs
   in swept {GameState.objects = clearedGoads pid (clearedDetentions pid (GameState.objects swept))}

-- CR 611.2a: "during its controller's next turn" pinned to a seat as a declare
-- attackers step ends on a turn that is its window (`windowReached`). From here
-- the row is an ordinary DuringTurnOf, so it lasts the rest of this turn (an
-- extra combat included) and ends with it. A control change before
-- then moves the window, one after does not (Gideon, Battle-Forged's 2015-06-22
-- ruling). A turn with no combat reaches no declare attackers step, so
-- endsAt asks `windowReached` itself as the turn ends.
--
-- data/scenarios/combat/cr-611-2a-wall-of-dust-follows-the-attacker-to-its-new-controller.json,
-- cr-611-2a-gideon-s-requirement-follows-a-creature-handed-over-before-combat.json,
-- cr-611-2a-a-skipped-combat-still-spends-wall-of-dust-s-window.json,
-- cr-611-2a-a-creature-taken-during-its-new-controller-s-turn-spends-that-turn-s-window.json
-- and cr-611-2a-a-window-spent-at-declare-attackers-stays-spent-after-a-later-control-change.json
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

-- CR 611.2a / 500.8: a combat phase has been reached -- it begins, or CR
-- 500.11 skips it whole. A "during that combat phase" row naming it
-- (Turn.addedCombatPhase's count, read against the schedule behind this phase)
-- becomes an ordinary "until end of combat" one (CR 500.5a) where the phase
-- begins and ends where it is skipped: that phase never happens, and the
-- restriction is that phase's alone (Bumi, Unleashed's 2025-10-02 ruling). A
-- row naming more phases than are left is one whose phase is gone, and ends
-- with it.
--
-- Pinned as the phase BEGINS, not read live through it, because CR 500.8 lets
-- an effect add another combat phase behind this one while it runs, which moves
-- the count.
--
-- data/scenarios/combat/cr-500-8-only-land-creatures-attack-in-bumi-unleashed-s-added-combat-phase.json
-- proves the pin, and
-- cr-500-8-a-skipped-added-combat-phase-takes-bumi-unleashed-s-restriction-with-it.json
-- the skip.
--
-- A "during its controller's next combat phase" row is pinned the same way
-- where the phase begins on a turn of its object's controller now (CR 702.26d
-- keeps a phased-out object waiting, windowReached's guard), and waits where
-- the phase is skipped: CR 500.11 passes it "as though it didn't exist", as
-- Secret of Bloodbending's 2025-10-02 ruling reads "their next combat phase".
-- data/scenarios' sizzling-soloist-s-second-resolution-makes-its-target-attack-in-the-next-combat
-- and sizzling-soloist-s-requirement-follows-its-target-to-a-new-controller
-- prove the pin, and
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
-- renumbered (Turn.recountCombatPhase) to go on naming the phase it named.
-- cr-500-8-world-at-war-after-last-night-together-leaves-its-restriction-at-its-own-combat
-- proves it.
recountCombatPhases :: (Natural.Natural -> Natural.Natural) -> GameState.GameState -> GameState.GameState
recountCombatPhases recount =
  mapExpiries $ \expiry -> case expiry of
    Expiry.DuringAddedCombatPhase named -> Expiry.DuringAddedCombatPhase (recount named)
    _ -> expiry

-- Is this turn the window "during its controller's next turn" names? A later
-- turn whose active player controls the object now. Whether the creature could
-- legally attack does not matter: the Gideon ruling's first paragraph keeps a
-- tapped or summoning-sick creature inside the window, where it just doesn't
-- attack. A phased-out permanent is not under its controller's control (CR
-- 702.26d), so its window waits.
windowReached :: GameState.GameState -> AfterObjectTurn.AfterObjectTurn -> Bool
windowReached gs afterObjectTurn =
  let oid = AfterObjectTurn.object afterObjectTurn
   in TurnRegisters.turnNumber (GameState.turn gs) > AfterObjectTurn.turn afterObjectTurn
        && Set.member oid (GameState.battlefield gs)
        && maybe False (Turn.isActive gs) (View.controllerOf oid gs)

-- CR 611.2: every stored row that carries an expiry, walked once. The ONE
-- place that asks a row for its expiry: every sweep, the rewrite and the offer
-- in this module go through it, and it reaches every stored row through
-- Parun.Engine.Stored.traverseRows, so a new kind of row is a build error in
-- `rowExpiry` until it says what its expiry is. `edit` is handed each row's
-- source and expiry and answers the expiry the row keeps, or Nothing to end it.
--
-- A row ended is DROPPED from its list, an object's play permissions (CR
-- 601.3, Object.playPermissions) included. Unspent mana is walked for the
-- delayed ability it carries (CR 603.7b, ManaUnit.spendTrigger), and only that
-- goes: the mana stays (CR 106.4). Proved by the scenario
-- the-unluckiest-planeswalker-s-mana-kept-past-the-turn-makes-no-gremlin.
traverseExpiries :: (Applicative f) => (ObjectId.ObjectId -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> GameState.GameState -> f GameState.GameState
traverseExpiries edit gs =
  let permission p = fmap (fmap (\e -> p {ExilePlayPermission.expiry = e})) (edit (ExilePlayPermission.source p) (ExilePlayPermission.expiry p))
      -- Nearly every object has none, and is kept rather than copied.
      object o
        | Foldable.null (Object.playPermissions o) = pure o
        | otherwise = fmap (\kept -> o {Object.playPermissions = Maybe.catMaybes kept}) (traverse permission (Object.playPermissions o))
      spend trigger = case SpendTrigger.expiry trigger of
        Nothing -> pure (Just trigger)
        Just e -> fmap (fmap (\e' -> trigger {SpendTrigger.expiry = Just e'})) (edit (SpendTrigger.source trigger) e)
      unit u = maybe (pure u) (fmap (\kept -> u {ManaUnit.spendTrigger = kept}) . spend) (ManaUnit.spendTrigger u)
      pool = fmap Mana.MkMana . traverse unit . Mana.unwrap
   in (\stored objects manaPool -> gs {GameState.stored = stored, GameState.objects = objects, GameState.manaPool = manaPool})
        <$> Stored.traverseRows (rowExpiry edit) (GameState.stored gs)
        <*> traverse object (GameState.objects gs)
        <*> traverse pool (GameState.manaPool gs)

-- One stored row under traverseExpiries' edit: the row kept under the expiry
-- `edit` answers, or ended.
--
-- A delayed trigger stating no duration (CR 603.7b) has no expiry to hand
-- over, so `edit` never sees it and it is kept. Neither does a pending queue's
-- entry: each is drained before the next priority window (the
-- StoredEffects fields say where), so no duration could end one first.
rowExpiry :: (Applicative f) => (ObjectId.ObjectId -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> StoredKind.StoredKind r -> r -> f (Maybe r)
rowExpiry edit kind row = case kind of
  StoredKind.Continuous -> withExpiry edit ContinuousEffect.source ContinuousEffect.expiry (\x e -> x {ContinuousEffect.expiry = e}) row
  StoredKind.Copy -> withExpiry edit ActiveCopy.source ActiveCopy.expiry (\x e -> x {ActiveCopy.expiry = e}) row
  StoredKind.Replacement -> withExpiry edit ActiveReplacement.source ActiveReplacement.expiry (\x e -> x {ActiveReplacement.expiry = e}) row
  StoredKind.PlayerEffect -> withExpiry edit ActivePlayerEffect.source ActivePlayerEffect.expiry (\x e -> x {ActivePlayerEffect.expiry = e}) row
  StoredKind.BlockRequirement -> withExpiry edit ActiveBlockRequirement.source ActiveBlockRequirement.expiry (\x e -> x {ActiveBlockRequirement.expiry = e}) row
  StoredKind.AttackRequirement -> withExpiry edit ActiveAttackRequirement.source ActiveAttackRequirement.expiry (\x e -> x {ActiveAttackRequirement.expiry = e}) row
  StoredKind.ObjectProhibition -> withExpiry edit ActiveObjectProhibition.source ActiveObjectProhibition.expiry (\x e -> x {ActiveObjectProhibition.expiry = e}) row
  StoredKind.AttackProhibition -> withExpiry edit ActiveAttackProhibition.source ActiveAttackProhibition.expiry (\x e -> x {ActiveAttackProhibition.expiry = e}) row
  StoredKind.Evasion -> withExpiry edit ActiveEvasion.source ActiveEvasion.expiry (\x e -> x {ActiveEvasion.expiry = e}) row
  StoredKind.RuleWaiver -> withExpiry edit ActiveRuleWaiver.source ActiveRuleWaiver.expiry (\x e -> x {ActiveRuleWaiver.expiry = e}) row
  StoredKind.IgnoredAbility -> withExpiry edit IgnoredAbility.source IgnoredAbility.expiry (\x e -> x {IgnoredAbility.expiry = e}) row
  StoredKind.LaterPayment -> withExpiry edit (PreventionRider.source . ActiveLaterPayment.payoff) ActiveLaterPayment.expiry (\x e -> x {ActiveLaterPayment.expiry = e}) row
  StoredKind.CopyCast -> withExpiry edit (ExilePlayPermission.source . ActiveCopyCast.permission) (ExilePlayPermission.expiry . ActiveCopyCast.permission) (\x e -> x {ActiveCopyCast.permission = (ActiveCopyCast.permission x) {ExilePlayPermission.expiry = e}}) row
  StoredKind.DelayedTrigger -> case DelayedTrigger.expiry row of
    Nothing -> pure (Just row)
    Just e -> fmap (fmap (\e' -> row {DelayedTrigger.expiry = Just e'})) (edit (DelayedTrigger.source row) e)
  StoredKind.PendingPreventionRider -> pure (Just row)
  StoredKind.PendingReplacementEffect -> pure (Just row)
  StoredKind.PendingSkipEffect -> pure (Just row)
  StoredKind.PendingEntryEffect -> pure (Just row)

-- One row that always states an expiry, under traverseExpiries' edit.
withExpiry :: (Functor f) => (ObjectId.ObjectId -> Expiry.Expiry -> f (Maybe Expiry.Expiry)) -> (r -> ObjectId.ObjectId) -> (r -> Expiry.Expiry) -> (r -> Expiry.Expiry -> r) -> r -> f (Maybe r)
withExpiry edit source expiry set row = fmap (set row) <$> edit (source row) (expiry row)

-- traverseExpiries under Identity: each row kept under the expiry `edit`
-- answers, or ended.
editExpiries :: (ObjectId.ObjectId -> Expiry.Expiry -> Maybe Expiry.Expiry) -> GameState.GameState -> GameState.GameState
editExpiries edit = Identity.runIdentity . traverseExpiries (\source -> Identity.Identity . edit source)

-- Every stored expiry rewritten in place.
mapExpiries :: (Expiry.Expiry -> Expiry.Expiry) -> GameState.GameState -> GameState.GameState
mapExpiries f = editExpiries (const (Just . f))

-- CR 611.2a: a sweep whose survivors are named by the row's source and expiry.
keepWhere :: (ObjectId.ObjectId -> Expiry.Expiry -> Bool) -> GameState.GameState -> GameState.GameState
keepWhere survives = editExpiries (\source expiry -> if survives source expiry then Just expiry else Nothing)

-- CR 500.5's first clause: effects lasting until the end of a step or phase
-- expire as it ends. The window that is ending is passed in, because only the
-- caller knows which one it is -- Engine.endStep for a step that ended
-- by itself, and at the end of the last step of a stepped phase there are TWO,
-- the step and the phase, so it calls this twice. Parun.Engine.Resolve's CR 725.1
-- and CR 725.2 arms are the other callers, for a PHASE ended part-way through,
-- where no last step runs to ask.
--
-- EQUALITY on the selector, not containment: CR 500.5a (repeated by CR 511.2)
-- is precisely the claim that an "until end of combat" effect does NOT expire
-- when the end of combat step ends as a step, and containment would end it at
-- the first combat step it saw. Parun.Engine.Turn.inWindow is the containment
-- test, and it answers a different question for a different reader.
--
-- A player's control lasting the combat phase ends here too, on every road out
-- of that phase for being here: GameState.control holds no Expiry, so the sweep
-- cannot see it. Scenario
-- secret-of-bloodbending-controls-an-opponent-for-their-next-combat-phase-only
-- proves the phase's own end, and
-- secret-of-bloodbending-s-control-ends-with-a-combat-phase-an-effect-ends CR
-- 725.2d's.
dropAtEndOf :: PhaseSelector.PhaseSelector -> GameState.GameState -> GameState.GameState
dropAtEndOf ending =
  (if ending == PhaseSelector.Step (Phase.Combat CombatStep.DeclareAttackers) then pinAfterDeclareAttackers else id)
    . (if ending == PhaseSelector.CombatPhase then endCombatControl else id)
    . sweep (EndOf ending)

-- CR 500.5: the rows of GameState.control that last a combat phase, dropped as
-- one ends. A row underneath survives and works again (CR 724.1a), and a player
-- left with none loses the key.
endCombatControl :: GameState.GameState -> GameState.GameState
endCombatControl gs =
  let outlives = (/= ControlDuration.UntilCombatEnds) . PlayerControl.duration
   in gs {GameState.control = Map.mapMaybe (NonEmpty.nonEmpty . NonEmpty.filter outlives) (GameState.control gs)}

-- CR 116.2c: every offer a payment could end right now, paired with the object
-- that stored it. The one reader of Expiry.WhenPaid outside the sweeps, and the
-- reason that arm is not Expiry.Never -- a duration nothing ends by time still
-- has to be FINDABLE by the player who may end it.
--
-- Every carrier, through sourcedExpiries: Parun.Types.Duration is one
-- vocabulary and any opcode taking a duration could print this one, so a carrier
-- left out would hold an effect that is offered to nobody and ends never. The
-- pair is the source and the offer -- the price, the seat and the resolution,
-- which is all CR 116.2c needs. WHICH of the resolution's effects is not asked,
-- since one printed sentence stores several and the rule ends the sentence.
paidExpiries :: GameState.GameState -> [(ObjectId.ObjectId, PaidExpiry.PaidExpiry)]
paidExpiries gs = do
  (source, Expiry.WhenPaid paid) <- sourcedExpiries gs
  pure (source, paid)

-- Every stored expiry in the game, paired with the object it came from:
-- traverseExpiries read rather than rebuilt.
sourcedExpiries :: GameState.GameState -> [(ObjectId.ObjectId, Expiry.Expiry)]
sourcedExpiries = Const.getConst . traverseExpiries (\source expiry -> Const.Const [(source, expiry)])

-- CR 502: the untap step, the window Expiry.DuringUntapStepOf names.
untapStep :: Phase.Phase
untapStep = Phase.Beginning BeginningStep.Untap
