{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

module Parun.Engine.Engine where

import Control.Monad ((<=<))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.Attraction as Attraction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Contraption as Contraption
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Daytime as Daytime
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Dungeon as Dungeon
import qualified Parun.Engine.EndEffect as EndEffect
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Binding as EventBinding
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.FaceDown as FaceDown
import qualified Parun.Engine.Foretell as Foretell
import qualified Parun.Engine.Fragmented as Fragmented
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Ignore as Ignore
import qualified Parun.Engine.Initiative as Initiative
import qualified Parun.Engine.LaterPayment as LaterPayment
import qualified Parun.Engine.Limit as Limit
import qualified Parun.Engine.LoopTally as LoopTally
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Monarch as Monarch
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerDesignation as PlayerDesignation
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Plot as Plot
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Rad as Rad
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Resolve.Slots as Resolve
import qualified Parun.Engine.Ring as Ring
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.Sba as Sba
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Shortcut as Shortcut
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Soulbond as Soulbond
import qualified Parun.Engine.SpaceSculptor as SpaceSculptor
import qualified Parun.Engine.Speed as Speed
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Summoning as Summoning
import qualified Parun.Engine.Suspend as Suspend
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.UntapRestriction as UntapRestriction
import qualified Parun.Engine.WaitingPeriod as WaitingPeriod
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.EndTurnSignal as EndTurnSignal
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.History as History
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PendingSkipEffect as PendingSkipEffect
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PriorityWindow as PriorityWindow
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.RestartSignal as RestartSignal
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnOpening as TurnOpening
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnResume as TurnResume
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- The interpreter seam: every decision the engine suspends on is answered here.
-- The PRIMITIVE form, and the only one that sees which game asked -- an Asked
-- carries the asking game's state and the games it is nested inside (CR 730.1a),
-- which CR 724.4's visibility split needs.
runGameAsked :: (Monad m) => (forall r. Asked.Asked GameState.GameState r -> m r) -> GameState.GameState -> Game.Type.Game a -> m (a, GameState.GameState)
runGameAsked answer gs game = Program.foldProgramM answer (State.runStateT game gs)

runGameAskedPure :: (forall r. Asked.Asked GameState.GameState r -> r) -> GameState.GameState -> Game.Type.Game a -> (a, GameState.GameState)
runGameAskedPure answer gs game = Program.foldProgram answer (State.runStateT game gs)

-- The seam for an answerer that does not care which game it is in.
runGame :: (Monad m) => (forall r. Prompt.Prompt r -> m r) -> GameState.GameState -> Game.Type.Game a -> m (a, GameState.GameState)
runGame answer = runGameAsked (answer . Asked.prompt)

runGamePure :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> Game.Type.Game a -> (a, GameState.GameState)
runGamePure answer = runGameAskedPure (answer . Asked.prompt)

-- One entry point from matchup to played game: the player list is DERIVED from it,
-- so a matchup player without a Player record is unrepresentable. CR 800.2 /
-- 806.2: the options are settled before the game begins, so they are an
-- argument here.
-- Parun.Engine.Driver.match is the same, for an answerer that runs in a monad.
runMatchPure :: (forall r. Prompt.Prompt r -> r) -> GameSettings.GameSettings -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> (Result.Result, GameState.GameState)
runMatchPure answer settings matchup =
  runGamePure answer (Setup.gameWith settings (fmap fst matchup)) (playFrom matchup)

-- The next entry of a cyclic order after 'pid', falling back to 'pid' when the
-- order is empty or does not mention it.
nextInOrder :: [PlayerId.PlayerId] -> PlayerId.PlayerId -> PlayerId.PlayerId
nextInOrder order pid = case dropWhile (/= pid) order of
  _ : y : _ -> y
  _ -> case order of
    h : _ -> h
    [] -> pid

-- CR 800.4a (last sentence): priority passes to the next player in turn order
-- who's still in the game. The seat is looked up in the FULL turn order
-- (Turn.turnOrder; GameState.seating is never shortened), so a player who has
-- ALREADY departed still has a position from which to find their successor -- which is how
-- priorityLoop's concede arm calls this. Total. Deliberately NOT shared with
-- Game.heirOnDeparture (CR 726.4 / 727.4), which anchors on the ACTIVE seat,
-- excludes it, and must return a Maybe.
nextStillPlaying :: GameState.GameState -> PlayerId.PlayerId -> PlayerId.PlayerId
nextStillPlaying gs pid =
  let order = Turn.turnOrder gs
      playing = Game.stillPlaying gs
      -- Everyone after `pid`, then the whole order again so the wrap is covered.
      scan = drop 1 (dropWhile (/= pid) order) <> order
   in case filter (\p -> Foldable.elem p playing) scan of
        h : _ -> h
        [] -> pid

-- CR 800.4j: a turn whose player has left continues without an active player, and
-- where they would receive priority the next player in turn order does instead.
-- TurnRegisters.activePlayer is deliberately NOT widened to a Maybe -- the turn still
-- BELONGS to that seat, CR 800.4m's durations and CR 101.4's APNAP anchor both
-- referencing it.
--
-- CR 805.5b: under the shared team turns option the active TEAM receives
-- priority, so a departed active player's still-playing teammate is asked first.
--
-- CR 807.5a: a Grand Melee game passes over a player without priority for the
-- stack (GrandMelee.eligible), as passPriorityFrom does.
priorityHolder :: GameState.GameState -> PlayerId.PlayerId
priorityHolder gs =
  case filter (\pid -> Foldable.elem pid (Game.stillPlaying gs)) (Turn.activePlayers gs) of
    holder : _ -> holder
    -- No active player is still playing, so this is nextStillPlaying, eligible.
    [] ->
      passPriorityFrom
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.passed = Set.empty
                }
          }
        (TurnRegisters.activePlayer (GameState.turn gs))

-- CR 117.3d / 805.5: who is asked after `pid` passes or leaves, given who has
-- passed in succession. Under the shared team turns option the team holds
-- priority, so each still-playing teammate who has not yet passed is asked
-- before it moves on (CR 805.5b's "no player on that team wishes to do
-- anything"), and then it goes to the next player in turn order off the team.
-- Without the option a player's team is themselves, and this is
-- nextStillPlaying. CR 807.5a: never to a player without priority for the
-- stack (GrandMelee.eligible).
passPriorityFrom :: GameState.GameState -> PlayerId.PlayerId -> PlayerId.PlayerId
passPriorityFrom gs pid =
  let playing = Game.stillPlaying gs
      order = Turn.turnOrder gs
      scan = filter (\p -> Foldable.elem p playing && GrandMelee.eligible gs p) (drop 1 (dropWhile (/= pid) order) <> order)
      teammate = Turn.sharesTurn gs pid
   in case filter (\p -> teammate p && not (Set.member p (TurnRegisters.passed (GameState.turn gs)))) scan of
        p : _ -> p
        [] -> case filter (not . teammate) scan of
          p : _ -> p
          [] -> nextStillPlaying gs pid

-- CR 502.3's untap, and its own "effects can keep one or more of a player's
-- permanents from untapping": such an effect takes the permanent out of the set
-- below and leaves it as it was (Parun.Engine.UntapRestriction), CR 101.2 being
-- what makes the "can't" beat the turn-based action.
--
-- CR 122.1d's stun counters are NOT one of those and are not subtracted here: a
-- replacement effect does not stop the permanent being determined to untap, it
-- takes the untap event once it happens (CR 614.6). That is Event.proposeUntap's
-- job, one paragraph down. One that can't be removed is a "can't"
-- (UntapRestriction.gathered).
--
-- FOUR carriers, subtracted together. The printed static one is re-derived live,
-- and a resolution's stored rows (StoredEffects.objectProhibitions) are read beside it,
-- both through UntapRestriction.gathered; the other two are stored on the
-- victim, and this is where each both applies and
-- ENDS, CR 701.43b putting the expiry in the untap step it bites in. They are two
-- fields because they name different seats: Object.doesNotUntapFor says "its
-- controller's next untap step[s]", so it is applied against the active
-- player's own permanents and counted down one step apiece, on those `begun`
-- names, theirs as the step began, too: phasing out in the step spends it
-- (docs/decisions/whether-an-untap-step-its-permanent-phases-out-in-is-its-controllers-next.md),
-- while Object.exertedBy says "YOUR next untap step" (CR 701.43a), so each active
-- player is dropped from EVERY permanent -- one that changed hands is neither held back at
-- its new controller's step nor left carrying a rider past the step that ends it.
--
-- What survives those is CR 502.3's own determination, the active player's to
-- make: first a card type to confine the untap to (UntapHold.OfChosenType,
-- Storage Matrix); then a printed "you may choose not to untap"
-- (UntapHold.Elective) offers its tapped permanents, and the ones they do not
-- pick stay tapped; a cap
-- (UntapHold.AtMost, Static Orb) offers the tapped permanents it counts, and
-- UntapRestriction.settle keeps every cap. Only a tapped permanent nothing else
-- holds back is offered, since for any other the untap's outcome is already
-- settled; a stunned one is, its stun counter (CR 122.1d) taking the untap only
-- once they have chosen it, so it counts against a cap: a replacement watches an
-- event that would happen (CR 614.1), and a cap's "can't" decides first which
-- untaps would (CR 101.2). Asked only where the answer
-- matters: a cap the offered permanents already fit, with nothing elective
-- among them, leaves every one to untap.
--
-- Over every active player at once (CR 805.4), each making their own
-- determination before any untaps, CR 805.6's "once all choices have been
-- made, the actions happen simultaneously". Beside theirs, what a
-- UntapHold.DuringOthersSteps rule untaps of a non-active player's permanents
-- (Seedborn Muse, Horizon Boughs) joins the same simultaneous untap, with no
-- choice in it (its ruling of 2007-07-15). A carrier above worded against its
-- controller's own untap step neither holds it back nor is spent by it, this
-- step not being that one (its ruling of 2004-10-04). Two are not so worded:
-- UntapRestriction.heldWholeStep names every permanent in the step (Blinding
-- Beam), and UntapHold.Never, worded against every untap, is asked in
-- Event.proposeUntap. A stun counter
-- (CR 122.1d) still takes it, any untap being its event.
--
-- Beside the untap, and not instead of it, the permanents an active player
-- marked Object.returnsDuringUntap return to their owners' hands, whoever
-- controls them (Undiscovered Paradise: "your" is its activator, CR 109.5, and
-- its ruling of 2004-10-04 returns it even if it is held back).
untapAll :: Settle.Settle -> [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> Game.Type.Game ()
untapAll settle begun actives = do
  determined <- traverse determineUntap actives
  gs <- State.get
  let others = do
        pid <- GameState.seating gs
        Monad.guard (not (Turn.isActive gs pid))
        Projection.controls pid gs
      extended =
        Set.unions
          ( do
              (UntapHold.DuringOthersSteps _, named) <- UntapRestriction.gathered (Projection.projectAll gs) others gs
              pure named
          )
      heldBack = UntapRestriction.heldWholeStep others gs
      untapping = Foldable.concatMap fst determined <> filter (\x -> Set.member x extended && not (Set.member x heldBack)) others
      -- One step each, whether held as the step began, now (phased in since), or
      -- both.
      spent = Set.fromList (begun <> Foldable.concatMap snd determined)
      countDown obj = obj {Object.doesNotUntapFor = Object.doesNotUntapFor obj - 1}
      returning = do
        oid <- Foldable.concatMap (\pid -> Projection.controls pid gs) (GameState.seating gs)
        Just obj <- [Game.lookupObject oid gs]
        Monad.guard (Foldable.any (\pid -> Set.member pid (Object.returnsDuringUntap obj)) actives)
        pure oid
      unexert obj = obj {Object.exertedBy = Foldable.foldr Set.delete (Object.exertedBy obj) actives}
      unmark obj = obj {Object.returnsDuringUntap = Foldable.foldr Set.delete (Object.returnsDuringUntap obj) actives}
  -- CR 502.3's two sentences, in its own order: DETERMINE which permanents will
  -- untap, then untap them all SIMULTANEOUSLY. Event.proposeUntap is the
  -- determining half -- rule 701.26b's guard plus the CR 614 loop, which is where
  -- CR 122.1d's stun counters take the event and are spent -- and the write below
  -- is the untapping, one State.modify' over the survivors so no permanent is
  -- upright while another is still being decided.
  --
  -- Event.untap is not called per permanent for exactly that reason: it writes as
  -- it goes, which is right for CR 701.26b's one-at-a-time roads (an Effect.Untap,
  -- an untap symbol) and wrong for this one.
  --
  -- The GameEvent.BecameUntapped records ride inside CR 502.3's own
  -- simultaneity: one Event.simultaneously bracket, so a card watching an untap
  -- sees the whole step as ONE event (CR 502.3) rather than as one event per
  -- permanent. Only the SURVIVORS are recorded, so rule 701.26b's guard gates the
  -- event as well as the write -- which is what CR 603.2e's "don't ... retrigger
  -- if it persists" asks of a permanent that was already upright.
  survivors <- Monad.filterM Event.proposeUntap untapping
  Event.simultaneously $ do
    State.modify' $ \live ->
      let untapped = Foldable.foldr (Map.adjust countDown) (Foldable.foldr Event.writeUntappedIn (GameState.objects live) survivors) spent
       in live
            { GameState.objects =
                if Foldable.any (\obj -> Foldable.any (\x -> Set.member x (Object.exertedBy obj)) actives) untapped
                  then Map.map unexert untapped
                  else untapped
            }
    Foldable.for_ survivors (State.modify' . Event.recordEvent . GameEvent.BecameUntapped)
    -- Spent before the move, so a move a replacement leaves on the battlefield
    -- does not return it again a step later, and on every object, so a permanent
    -- phased out through the step has missed it (CR 702.26b).
    State.modify' $ \live ->
      let marked = Foldable.any (\obj -> Foldable.any (\x -> Set.member x (Object.returnsDuringUntap obj)) actives) (GameState.objects live)
       in if marked then live {GameState.objects = Map.map unmark (GameState.objects live)} else live
    Monad.void (Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Hand)) returning))
  -- CR 603.10's board just after the untap, filed while the game still stands
  -- in the untap step: no priority comes until the upkeep (CR 502.4), whose
  -- settle would otherwise file it, and a BecomesTapState's `while` reads the
  -- step off it (The Ninth Doctor).
  State.modify' Trigger.fileBoards

-- CR 502.3: the permanents `pid` controls that an Object.doesNotUntapFor holds.
heldOneShot :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
heldOneShot pid gs = filter (\oid -> maybe False ((> 0) . Object.doesNotUntapFor) (Game.lookupObject oid gs)) (Projection.controls pid gs)

-- One active player's half of `untapAll`: the permanents `pid` determines will
-- untap, and the ones an Object.doesNotUntapFor holds.
determineUntap :: PlayerId.PlayerId -> Game.Type.Game ([ObjectId.ObjectId], [ObjectId.ObjectId])
determineUntap pid = do
  gs <- State.get
  let ids = Projection.controls pid gs
      pcs = Projection.projectAll gs
      restrictions = UntapRestriction.gathered pcs ids gs
      holding hold =
        Set.unions
          (fmap snd (filter (\(h, _) -> h == hold) restrictions))
      prohibited = Set.union (holding UntapHold.Forbidden) (holding UntapHold.Never)
      elective = holding UntapHold.Elective
      caps = do
        (UntapHold.AtMost n, counted) <- restrictions
        pure (n, counted)
      asks f oid = maybe False f (Game.lookupObject oid gs)
      exerted = asks (Set.member pid . Object.exertedBy)
      tapped = asks ((== TapState.Tapped) . Object.tapped)
      unheld = filter (\oid -> not (Set.member oid prohibited) && not (Foldable.elem oid held) && not (exerted oid)) ids
      held = heldOneShot pid gs
  -- CR 101.2 / 205.2a: each card-type choice (UntapHold.OfChosenType, Storage
  -- Matrix) is made first and holds back what it names that lacks the chosen
  -- type, before any cap counts, a cap combining with it (its ruling of
  -- 2005-08-01). A permanent of two listed types has the chosen one if either
  -- is chosen. Asked only where the answer matters: when every type would
  -- untap the same tapped permanents, nothing can tell the options apart.
  let hasType t oid = Set.member t (Projection.cardTypesGiven pcs oid gs)
      typeChoice kept (types, governed) = do
        let reached = filter (\oid -> tapped oid && Set.member oid governed) kept
            untappedBy t = filter (hasType t) reached
        chosen <- case (reached, NonEmpty.nonEmpty (ListUtils.nubOrd (fmap untappedBy (NonEmpty.toList types)))) of
          (first : _, Just (_ :| _ : _)) -> do
            answer <- Game.choose (Prompt.ChooseCardType (Decide.deciderFor pid gs) pid first types)
            pure (if Foldable.elem answer types then answer else NonEmpty.head types)
          _ -> pure (NonEmpty.head types)
        pure (filter (\oid -> not (Set.member oid governed) || hasType chosen oid) kept)
  allowed <-
    Foldable.foldlM
      typeChoice
      unheld
      ( do
          (UntapHold.OfChosenType types, governed) <- restrictions
          pure (types, governed)
      )
  -- The prompt's object is the first permanent offered: a turn-based action has
  -- no source of its own to name (Contraption.crank's reading).
  let capped oid = Foldable.any (Set.member oid . snd) caps
      offered = filter (\oid -> tapped oid && (Set.member oid elective || capped oid)) allowed
      overflows = Foldable.any (\(n, counted) -> Natural.length (filter (\x -> Set.member x counted) offered) > n) caps
      -- The tightest cap counting every offered permanent bounds any answer.
      ceiling_ = case ( do
                          (n, counted) <- caps
                          Monad.guard (Foldable.all (\x -> Set.member x counted) offered)
                          pure n
                      ) of
        [] -> Nothing
        ns -> Just (Foldable.minimum ns)
  untapping <- case offered of
    first : _
      | overflows || Foldable.any (\x -> Set.member x elective) offered -> do
          chosen <- Game.choose (Prompt.ChooseAnyNumber (Decide.deciderFor pid gs) pid first AnyNumberOf.ToUntap offered ceiling_ Seq.empty)
          let settled = UntapRestriction.settle caps elective offered chosen
          pure (filter (\oid -> Foldable.notElem oid offered || Set.member oid settled) allowed)
    _ -> pure allowed
  pure (untapping, held)

-- CR 302.6: permanents the active player controls as their turn begins are no
-- longer summoning sick (`openTurn`).
-- The record names `pid`, so it answers CR 302.6 only for `pid`, and it iterates
-- `Projection.controls`, so it settles for whoever CURRENTLY controls the
-- permanent: Control Magic grants control indefinitely, so the creature can still
-- be the thief's at their own turn. A phased-out permanent `pid` controlled as it
-- phased out is settled too, CR 702.26d keeping it under that control.
settleAll :: PlayerId.PlayerId -> Game.Type.Game ()
settleAll pid = do
  gs <- State.get
  let settle obj = obj {Object.sickness = Sickness.Settled pid}
      phasedOut = Map.keys (Map.filter ((== pid) . Game.storedPlayer) (GameState.phasedOut gs))
      ids = Projection.controls pid gs <> phasedOut
  State.put gs {GameState.objects = Foldable.foldr (Map.adjust settle) (GameState.objects gs) ids}

-- CR 302.6 / 305.2: what the turn's beginning owes each active player still
-- playing (CR 800.4j), run as its first step is reached and before CR 500.11
-- is asked, so a skipped untap step or beginning phase owes it too, a CR 500.8
-- additional untap step does not repeat it, and a turn whose phases are
-- reversed (Topsy Turvy) owes it at its end step rather than its last.
openTurn :: Game.Type.Game ()
openTurn = do
  live <- State.gets (\gs -> filter (\pid -> Foldable.elem pid (Game.stillPlaying gs)) (Turn.activePlayers gs))
  Foldable.for_ live $ \pid -> do
    settleAll pid
    State.modify' $ \gs ->
      -- CR 305.2: the allowance is per TURN. DELETED rather than set to 0, so
      -- "has played none" has one representation.
      gs {GameState.landsPlayed = Map.delete pid (GameState.landsPlayed gs)}

-- CR 702.30a's clock, one seat at a time: `pid`'s upkeep is beginning, so an
-- open window of theirs moves on one place and one that has already run its
-- upkeep is dropped. Only `pid`'s, rule 702.30a measuring the window in the
-- upkeeps of the player whose control it asks about, so a permanent stolen and
-- given back has an untouched clock for the seat that did not take a turn in
-- between. Dropping rather than marking spent: `Event.sampleControl` opens a
-- window on an ARRIVAL and never on an absence, so there is nothing for a
-- tombstone to suppress, and Parun.Types.ControlClock says why "no window" then
-- has one representation. A phased-out permanent's clock runs on (CR 702.26d;
-- Old Fogey's ruling of 2020-02-29).
advanceControlClock :: PlayerId.PlayerId -> Game.Type.Game ()
advanceControlClock pid = do
  gs <- State.get
  let step clock = case clock of
        ControlClock.Gained -> Just ControlClock.SinceLastUpkeep
        ControlClock.SinceLastUpkeep -> Nothing
      tick obj = obj {Object.controlClock = Map.update step pid (Object.controlClock obj)}
  State.put gs {GameState.objects = Foldable.foldr (Map.adjust tick) (GameState.objects gs) (Set.toList (GameState.battlefield gs) <> Map.keys (GameState.phasedOut gs))}

-- CR 514.1's cleanup discard -- NOT CR 514.2, the sweep beside it. The choice is
-- the player's: trimming front-of-hand would be the engine choosing what to
-- pitch. The answer is filtered to cards actually in hand and capped at the
-- excess, so a misbehaving interpreter cannot discard someone else's card or
-- overshoot; one that returns too few simply discards too few.
discardToHandSize :: PlayerId.PlayerId -> Game.Type.Game ()
discardToHandSize pid = do
  gs <- State.get
  -- CR 402.2, not CR 103.5: the maximum hand size is its own rule and its own
  -- seven, and an effect may remove it entirely (Reliquary Tower).
  case PlayerEffect.maximumHandSize pid gs of
    Nothing -> pure ()
    Just limit -> do
      let held = Game.zoneMembers Zone.Hand pid gs
          excess = Foldable.length held - Natural.toIntSaturating limit
      Monad.when (excess > 0) $ do
        let decider = Decide.deciderFor pid gs
        chosen <- Game.choose (Prompt.ChooseDiscard decider pid held (Int.toNaturalSaturating excess) Seq.empty)
        -- Filtered, deduplicated and completed from the hand, the CR 701.9b
        -- discard's posture: a short answer still discards down (CR 514.1).
        let valid = ListUtils.nubOrd (filter (\x -> Foldable.elem x held) chosen)
            filler = filter (\x -> Foldable.notElem x valid) held
            toDiscard = take excess (valid <> filler)
        -- CR 701.9a, through the shared discard funnel, so it records a discard
        -- for a rule 701.9a trigger -- then a trigger waiting during the cleanup
        -- step, CR 514.3a's condition (`cleanupException`).
        -- One event group: rule 514.1's discard is one action.
        Event.simultaneously (Foldable.traverse_ (Event.discard (Resolve.settleWith playSubgame) DiscardCause.Ordinary pid) toDiscard)

-- CR 103.8a: in a two-player game the player who plays first skips the draw
-- step of their first turn; CR 103.8b / 810.6, in Two-Headed Giant the team who
-- plays first does, every member of it being an active player on that turn (CR
-- 805.4a); CR 103.8c and CR 800.7, in other multiplayer games nobody does. CR
-- 800.1 makes a multiplayer game one that BEGINS with more than two players,
-- and seating is the permanent roster, so a three-player game down to two
-- survivors still does not skip. The whole step is skipped (CR 500.11), not
-- just its draw: runStep asks this ahead of the replacement system. Every draw
-- step of that turn, a CR 500.8 added one included
-- (docs/decisions/whether-an-added-draw-step-on-the-first-turn-is-skipped.md).
skipsDraw :: GameState.GameState -> Bool
skipsDraw gs =
  Turn.isFirstTurnOfGame gs
    && (Foldable.length (GameState.seating gs) <= 2 || GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)))
    && case GameState.seating gs of
      starter : _ -> starter == TurnRegisters.activePlayer (GameState.turn gs)
      [] -> False

runTurnBasedActions :: Phase.Phase -> Game.Type.Game ()
runTurnBasedActions phase = do
  active <- State.gets (TurnRegisters.activePlayer . GameState.turn)
  -- CR 800.4j: a turn whose player has left the game continues to its completion
  -- without an active player, so the turn-based actions the rules assign to THE
  -- ACTIVE PLAYER -- untap (CR 703.4c), draw (CR 703.4d), choose the defending
  -- player (CR 703.4h), declare attackers (CR 703.4i), the cleanup discard (CR
  -- 703.4n) -- have no subject. Declare blockers (CR 703.4j) belongs to the
  -- defending player and CR 703.4p's sweep is the GAME's action, so neither is
  -- guarded.
  --
  -- CR 800.4h reaches the CHOICES on that list -- a choice a rule requires of a
  -- departed player is made by the next player in turn order -- and only the
  -- defending-player one survives it: after CR 800.4a the departed player owns no
  -- card and controls no permanent, so which permanents untap (CR 703.4c), which
  -- creatures attack (CR 703.4i) and which cards are discarded (CR 703.4n) are
  -- each chosen from an empty set whoever is asked, and the draw (CR 703.4d) is
  -- no choice at all. Combat.designateDefenders is where the one that is left
  -- gets reassigned, which is why the beginning of combat arm below takes no
  -- guard.
  --
  -- CR 805.4 / 805.9: under the shared team turns option every member of the
  -- active team is an active player, so each still playing (`live`) takes the
  -- actions that are the active player's own.
  -- The draws come in the order the team likes (CR 805.6a, Event.inDrawOrder).
  --
  -- CR 805.6 lets the team order its members' untap and discard choices; seat
  -- order stands in, since each chooses only among their own objects and the
  -- actions happen together.
  primary <- State.gets (\x -> Game.primaryOf x active)
  live <- State.gets (\gs -> filter (\pid -> Foldable.elem pid (Game.stillPlaying gs)) (Turn.activePlayers gs))
  case phase of
    Phase.Beginning BeginningStep.Untap -> do
      -- CR 502.1 / 703.4a: phasing, immediately after the step begins. Inside the
      -- CR 800.4j guard, rule 502.1 ranging over what THE ACTIVE PLAYER controls;
      -- a row keyed to a player who left EARLIER never reaches it, CR 800.4k
      -- giving that seat no turn, so CR 702.26n's reschedule is at the walk.
      --
      -- What Object.doesNotUntapFor holds is read before it, a permanent phased
      -- out in this step having reached it.
      begun <- State.gets (\gs -> Foldable.concatMap (\pid -> heldOneShot pid gs) live)
      Foldable.for_ live (State.modify' . Phasing.phasingEvent)
      -- CR 702.145c / 702.26f: what the phasing turns over or ends, before the
      -- day/night check and the untap read the board.
      Settle.observed (Resolve.settleWith playSubgame)
      -- CR 603.8: each of rule 502's turn-based actions leaves a board.
      State.modify' Trigger.fileBoards
      -- CR 502.2 / 703.4b: the day/night check, second in the step and BEFORE the
      -- untap itself (CR 502.3 / 703.4c). Outside the CR 800.4j guard, rule 703.4b
      -- making it the GAME's action.
      _ <- Daytime.untapCheck
      -- CR 701.27i: what an "as this transforms" rewrite queued runs while the
      -- permanent transforms, so a Curse of Leeches is attached before the
      -- upkeep's triggers and CR 704.5m look.
      Resolve.runReplacementEffects playSubgame
      State.modify' Trigger.fileBoards
      untapAll (Resolve.settleWith playSubgame) begun live
      -- CR 614.6: what a run-effects untap rewrite queued is the modified event,
      -- so it happens in this step, before the upkeep's first CR 704.3 check
      -- (Edge of Malacol's counters on a phased-in 0/0).
      Resolve.runReplacementEffects playSubgame
    -- CR 805.4b: each player on the active team draws.
    -- CR 503.1 gives the upkeep no turn-based action; the Unstable FAQ adds the
    -- crank (CR 701.45a leaving it out of the rules), the active player's, so
    -- it takes the CR 800.4j guard. The Gatherer rulings gate it on
    -- controlling a Contraption; Clock of DOOOOOOOOOOOOM!'s crank has no gate.
    Phase.Beginning BeginningStep.Upkeep -> Foldable.for_ live $ \pid -> do
      gs <- State.get
      Monad.when (Attraction.controlsSubtype Subtype.Contraption pid gs) (Contraption.crank pid)
    -- CR 504.1 / 121.2c: the active players' turn-based draws, then the draws a
    -- static ability gives each other player during this step, in turn order
    -- (Teferi, Who Slows the Sunset's emblem, whose ruling puts its draw after
    -- the active player's with no priority between). Each row's draw is an
    -- instruction of its own (CR 121.2a), counted when that player's turn to
    -- draw comes.
    Phase.Beginning BeginningStep.DrawStep -> do
      others <- State.gets (\gs -> filter (not . Turn.isActive gs) (Game.apnapOrder gs))
      let settle = Resolve.settleWith playSubgame
          draw pid = do
            isActive <- State.gets (\x -> Turn.isActive x pid)
            if isActive
              then Event.drawForTurn settle (DrawKind.TurnBased pid) pid
              else do
                n <- State.gets (PlayerEffect.drawStepDraws pid)
                Monad.replicateM_ (Natural.toIntSaturating n) (Event.drawForTurn settle DrawKind.Other pid)
      Monad.void (Event.inDrawOrder (live <> others) draw)
    -- CR 703.4h: choose the defending player. The active player's action (CR
    -- 507.1), and the one item on the list CR 800.4h hands to another seat rather
    -- than dropping, so it is NOT guarded here -- designateDefenders asks
    -- Game.ruleChooser who makes the choice.
    Phase.Combat CombatStep.BeginningOfCombat -> Combat.designateDefenders
    -- CR 805.10b: the active team declares one combined attack, which its
    -- primary player makes (CR 805.2).
    Phase.Combat CombatStep.DeclareAttackers -> Monad.unless (Foldable.null live) (Combat.declareAttackers performManaAbility primary)
    Phase.Combat CombatStep.DeclareBlockers -> Combat.declareBlockers performManaAbility
    Phase.Combat CombatStep.CombatDamage -> do
      -- CR 510.4: deal this step's damage; if it was the first-strike step,
      -- splice a second combat damage step in after it. CR 510.3's between-steps
      -- priority and its SBA check come free from the step machinery.
      needSecond <- Damage.dealCombatDamage (Resolve.settleWith playSubgame)
      -- CR 614.1a: what a run-effects rewrite put in a replaced event's place
      -- runs HERE, before the step's SBA check and before the riders below.
      Resolve.runReplacementEffects playSubgame
      -- CR 615.5's "immediately afterward": a shield this wave spent runs its
      -- additional effect HERE, before the step's SBA check, so Test of Faith's
      -- +1/+1 counters are on the blocker before CR 704.5g asks about lethality.
      Resolve.runPreventionRiders playSubgame
      Monad.when needSecond $
        State.modify'
          ( \gs ->
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.remaining = Turn.spliceStep (Phase.Combat CombatStep.CombatDamage) (TurnRegisters.remaining (GameState.turn gs))
                      }
                }
          )
    -- CR 505.4 / 703.4f / 715.3c: a lore counter onto each Saga its controller
    -- has with chapter abilities. A turn-based action, not a trigger, which is why
    -- it lives here and not in the gatherer; the active player's, so it takes the
    -- CR 800.4j guard. Then CR 703.4g / 718.4's roll to visit, by each of those
    -- players who controls an Attraction.
    Phase.PrecombatMain -> do
      -- CR 703.4e / 904.9: first, each archenemy sets a scheme in motion.
      Foldable.for_ live $ \pid -> do
        archenemy <- State.gets (Archenemy.isArchenemy pid)
        Monad.when archenemy (Archenemy.setInMotion Nothing pid)
      Foldable.traverse_ (advanceSagas phase) live
      Foldable.for_ live $ \pid -> do
        visits <- State.gets (Attraction.controlsSubtype Subtype.Attraction pid)
        Monad.when visits (Resolve.rollToVisit playSubgame pid)
    -- CR 513.1 gives the end step no turn-based action; bedtime story moves CR
    -- 715.3c's here for its Sagas (Saga.loreStepOf).
    Phase.Ending EndingStep.EndStep -> Foldable.traverse_ (advanceSagas phase) live
    -- CR 511.1: the end of combat step has no turn-based actions, so no arm here.
    -- CR 511.3's removal from combat is an end-of-STEP action; runStep does it.
    Phase.Ending EndingStep.Cleanup -> do
      Foldable.traverse_ discardToHandSize live
      -- CR 603.8: the discard is over before CR 514.2's effects end.
      State.modify' Trigger.fileBoards
      -- CR 514.2's second action, the same one CR 500.11's skipped ending phase
      -- takes the other road to. NOT guarded: CR 703.4p is the game's action, so
      -- it runs with no active player. Mana.endManaRetention only ENDS the
      -- retention -- the mana itself is taken by this same step's CR 500.5 sweep
      -- at its end, which makes retained mana outlive every earlier step. This is
      -- the one reachable CR 603.3a window that Snapshots.battlefieldWhenTriggered
      -- closes: the discard above has fired a rule 701.9a trigger, CR 514.3a does
      -- not place it until after this line, and an "until end of turn" control
      -- effect ending here would otherwise credit it to whoever got the permanent
      -- back.
      cleanupSecondAction
    _ -> pure ()

-- CR 505.4 / 703.4f / 715.3c's ACTION half: one lore counter onto each Saga this
-- player controls that has one or more chapter abilities and whose
-- Saga.loreStepOf is `phase`. Here rather than in
-- Parun.Engine.Saga, which sits below Parun.Engine.Event.Core in the import graph and so
-- can classify which Sagas advance but cannot call the CR 122.6 placement funnel.
-- Through Event.putCounters, so the placement records the event CR 715.2b's
-- chapter abilities are gathered from.
--
-- ByRule, which is CR 614.16's answer: that rule's replacement effects reach a
-- placement made by a resolving spell or ability, and CR 609.1 makes a turn-based
-- action neither. So Doubling Season does NOT advance a Saga two chapters a turn,
-- though it DOES double the lore counter CR 715.3a's replacement gives it as it
-- enters. The player it carries is rule 715.3c's "that player", which is
-- load-bearing: a clause naming a PLAYER (Vorinclex) does reach this placement.
--
-- One event over the player's Sagas: CR 703.4f is one action.
advanceSagas :: Phase.Phase -> PlayerId.PlayerId -> Game.Type.Game ()
advanceSagas phase pid = do
  gs <- State.get
  let pcs = Projection.projectAll gs
  Event.simultaneously $
    Foldable.traverse_ (\oid -> Event.putCounters (CounterCause.ByRule pid) oid CounterKind.Lore 1) (Saga.advancing phase (\oid -> Projection.controllerOf oid gs) pid pcs gs)

-- CR 603.3: put each triggered ability that fired since the last placement on the
-- stack, in APNAP order (CR 603.3b), with each controller choosing the order
-- among their own. The sourceless inherent abilities are gathered apart but
-- placed in ONE batch with everything else, CR 603.3b giving a controller the
-- choice over every ability they control. Its TWO-PART process runs in the rule's
-- own order: first every trigger whose condition isn't another ability
-- triggering, then the rest. Both passes come out of ONE gathered batch, so the
-- split is by the event each trigger fired off -- `reacts` is the classification.
--
-- CR 800.4d, SECOND sentence, needs no separate filter: `orderPending` groups by
-- `apnapPlayers`, which restricts every group to a still-playing controller. Two
-- carriers can still reach it with a departed controller -- a DELAYED ability,
-- proved by data/scenarios/trigger/cr-800-4d-a-departed-player-s-tidal-wave-delayed-ability-is-not-put-on-the-stack.json,
-- and an OBJECT-BORNE one
-- reading CR 603.3a's controller from Snapshots.battlefieldWhenTriggered, proved
-- by Parun.DepartureSpec's "CR 603.3a/800.4d a borrowed permanent's trigger is
-- the departing player's, so it is never put on the stack". CR 800.4d's FIRST
-- sentence and CR 800.4b's SECOND are enforced at the head of
-- `Event.createTokens`.
placePendingTriggers :: Game.Type.Game Bool
placePendingTriggers = placePendingTriggersGiven Nothing

-- placePendingTriggers, CR 603.8's scan of the live board reading `given`, a
-- Snapshot of it (settlePasses).
placePendingTriggersGiven :: Maybe Snapshot.Snapshot -> Game.Type.Game Bool
placePendingTriggersGiven given = do
  gs <- State.get
  let -- The unscanned events with their CR 608.2f groups still on them, which
      -- every gatherer below reads: a group's CR 603.10 sample is the board as
      -- it stood immediately after the group's events.
      logged = Event.unscannedGrouped gs
      -- CR 726.2, 727.2, 702.179d, 729.1 and 901.8: the rulebook's inherent
      -- triggers hang on no object, and CR 309.4c's room abilities hang on a
      -- dungeon card whose room abilities CR 309.4c mints rather than prints.
      -- So Event.gatherTriggers, which asks each object what its face
      -- triggers, has nowhere to find any of them. Gathered apart through the
      -- same matcher, from the SAME snapshot and before the watermark bump, then
      -- merged into the one batch below: placing them after the ordered batch
      -- would make them resolve first, by the engine's choice rather than the
      -- player's.
      sourceless board = Monarch.abilities board <> Initiative.abilities board <> Speed.abilities board <> Rad.abilities board <> Planechase.abilities board
      inherent = Trigger.inherentTriggers (\board -> fmap (\(pid, ability) -> (TriggerSource.Sourceless, pid, ability)) (sourceless board) <> Dungeon.abilities board) logged gs
  -- The CR 603.10a look-back in Event.eventTriggers, over the same grouped
  -- snapshot inherentTriggers took.
  -- Not in the `let` because it can ASK -- CR 603.7b's second sentence is a
  -- question for the controller of a delayed entry that matched two simultaneous
  -- occurrences -- and it is asked BEFORE the watermark below moves, so the game
  -- the question carries is the one the batch occurred in.
  (pending, surviving) <- Event.gatherTriggers given logged gs
  -- MODIFY rather than put the snapshot back: the gather above may have asked a
  -- question, and Game.choose restarts Bookkeeping.sinceQuestion, which CR
  -- 104.4b's mandatory-loop watchdog reads. Putting `gs` would drop that. Nothing
  -- else can have moved -- the gather records no events -- so every field below
  -- reads the same value either way.
  State.modify' $ \g ->
    g
      { GameState.turn =
          (GameState.turn g)
            { TurnRegisters.scannedThrough = Natural.length (TurnRegisters.events (GameState.turn g))
            },
        -- CR 603.10's per-group samples are spent with the batch they were taken
        -- for. Cleared rather than left standing, which bounds both the map and
        -- the game states its unforced thunks retain. CR 603.8's held boards are
        -- spent likewise, and so are the samples the board at the last control
        -- sample carries, forced so that it lets them go.
        GameState.snapshots =
          (GameState.snapshots g)
            { Snapshots.boardAtControlSample = case Snapshots.boardAtControlSample (GameState.snapshots g) of
                Nothing -> Nothing
                Just board -> let spent = board {GameState.snapshots = (GameState.snapshots board) {Snapshots.battlefieldWhenTriggered = Map.empty}} in seq spent (Just spent),
              Snapshots.heldBoards = [],
              Snapshots.boardAfterEvent = Map.empty,
              Snapshots.boardBeforeEvent = Map.empty,
              Snapshots.battlefieldWhenTriggered = Map.empty
            },
        GameState.stored = (GameState.stored g) {StoredEffects.delayedTriggers = surviving}
      }
  -- CR 605.4a: a triggered mana ability "doesn't go on the stack ... it resolves
  -- immediately after the mana ability that triggered it". Dropped from the
  -- batch HERE rather than never gathered, because the same gather is what an
  -- ordinary trigger watching the same event rides;
  -- Parun.Engine.Cost.applyManaTriggers has already applied these off the
  -- events that fired them, reading the same classifier.
  --
  -- Only `pending` is filtered. CR 605.1b's conditions are all EVENT conditions
  -- (ManaAbility.triggersFromMana), so no state trigger and neither inherent
  -- gather above can produce one. A delayed entry can (Molten Tide), and
  -- applyManaTriggers has applied it too.
  --
  -- CR 605.5a: the EVENT that fired it decides too, so a trigger watching mana
  -- added by an ability that resolved (Caged Sun off Crumbling Vestige) is no
  -- mana ability and is placed here like any other.
  gathered <- reactions (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs)) (Snapshots.boardAfterEvent (GameState.snapshots gs)) (filter (\p -> not (ManaAbility.isTriggeredManaAbility (fmap (LoggedEvent.event . NonEmpty.head) (PendingTrigger.firedBy p)) (PendingTrigger.ability p))) pending <> inherent)
  -- CR 603.3b's two sentences, run one after the other rather than ordered
  -- together and placed at the end: the rule's first sentence PUTS its abilities
  -- on the stack before its second is reached, which is observable both in the
  -- ordering prompt and in CR 603.3d's target choices.
  first <- orderPending (filter (not . reacts) gathered)
  Foldable.traverse_ placeChosen first
  second <- orderPending (filter reacts gathered)
  Foldable.traverse_ placeChosen second
  pure (not (Foldable.null first) || not (Foldable.null second))

-- CR 603.3b's classification, asked of one pending trigger: is the condition that
-- fired it another ability triggering? Read off the EVENT that fired it rather
-- than off the ability's conditions, since an ability with several (CR 603.1b) is
-- sorted by the one that matched -- proved by Parun.TriggerSpec's "CR 603.3b an
-- ability with two trigger conditions is placed by the one that fired". A
-- trigger with no event (a state trigger, a reflexive one, a batch-wide
-- inherent gather) fired off no ability triggering, so belongs to the first pass.
reacts :: PendingTrigger.PendingTrigger -> Bool
reacts = Maybe.isJust . (Event.abilityTriggeredOf . LoggedEvent.event . NonEmpty.head <=< PendingTrigger.firedBy)

-- CR 603.3b: "if MULTIPLE ABILITIES HAVE TRIGGERED since the last time a player
-- received priority" -- so an ability that triggers off another ability
-- triggering is part of the SAME batch, and has to be gathered before any of the
-- batch goes on the stack. So: record a GameEvent.AbilityTriggered for every
-- trigger gathered so far, scan those new events for the abilities they in turn
-- fire, and repeat until a round finds nothing. MINTING AN EVENT rather than
-- inspecting the pending set directly, because an ability triggering IS a game
-- event -- rule 603.3b says so by making it a trigger condition -- so the
-- existing machinery applies unchanged. EVENT triggers and the CR 603.7 delayed
-- store are scanned; state triggers are not, matching no event. No
-- bound on the rounds, and none needed: the one condition of this class
-- (TriggerCondition.AbilityWatch) watches a Saga's final chapter ability,
-- which triggers off lore counters (CR 715.2b), or an ability a creature's
-- attack (CR 508.3) or a permanent's entering (CR 603.6a) caused to trigger,
-- never one that triggered off an ability triggering, so what reacts to it
-- fires nothing further. Every round is
-- filtered by `Event.withinTriggerLimit` first, the ONE place a "triggers only once"
-- rider is spent.
--
-- The delayed store is re-run over the round's records ALONE, so an entry is
-- spent (CR 603.7b) only by a record it matched, and one that matched none
-- survives for a later round -- proved by Parun.TriggerSpec's "CR 603.7b a
-- non-final chapter triggering leaves the one-shot entry armed". Its CR 603.12
-- reflexive entries fired at the batch's first gather, which spent them.
--
-- `samples` are the CR 603.10 samples the first round was gathered over, kept
-- for `recordTriggered` past their clearing, and `boards` the games those events
-- left (Snapshots.boardAfterEvent), kept likewise for it and the round's own
-- gather. A later round is handed none: it holds abilities that triggered off
-- another ability triggering, which no condition watches.
reactions :: Map.Map EventGroup.EventGroup (Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)) -> Map.Map EventGroup.EventGroup GameState.GameState -> [PendingTrigger.PendingTrigger] -> Game.Type.Game [PendingTrigger.PendingTrigger]
reactions samples boards incoming = do
  before <- State.get
  case Event.withinTriggerLimit before incoming of
    [] -> pure []
    limited -> do
      -- CR 603.3: each ability's id as a stack object, reserved here so the
      -- record below can name it; placeOne spends it.
      batch <- traverse reserve limited
      -- One CR 704.3 event group EACH, not one `Event.simultaneously` bracket
      -- around the lot: a batch is "the abilities that have triggered since the
      -- last time a player received priority" (CR 603.3b), which can have
      -- triggered off different events at different moments.
      State.modify' (\g -> Foldable.foldl' (flip (recordTriggered samples boards before)) g batch)
      -- The per-GAME rider's own record, written beside the log because the log
      -- is cleared at the turn handoff. Only that rider's bearers are stored, so
      -- the record stays the size of the rider's use rather than the game's.
      State.modify' (\g -> g {GameState.history = (GameState.history g) {History.triggeredThisGame = History.triggeredThisGame (GameState.history g) <> Seq.fromList (Maybe.mapMaybe (perGameRecord before) batch)}})
      -- The boards the batch's events left are put back for the gather, which
      -- reads an entrant as it entered (CR 603.6a, Event.Match.atEntry).
      gs <- State.gets (\g -> g {GameState.snapshots = (GameState.snapshots g) {Snapshots.boardAfterEvent = Map.union (Snapshots.boardAfterEvent (GameState.snapshots g)) boards}})
      let recorded = Event.unscannedGrouped gs
          fresh = Event.reactionTriggers recorded gs
      -- A CR 603.7 entry watching an ability trigger. Can ASK (CR 603.7b), so
      -- the store is written back by modify below rather than by putting `gs`.
      (fromDelayed, surviving) <- Trigger.delayedPending recorded gs
      -- The round's own events are consumed here, CR 603.10's samples with them.
      State.modify'
        ( \g ->
            g
              { GameState.turn =
                  (GameState.turn g)
                    { TurnRegisters.scannedThrough = Natural.length (TurnRegisters.events (GameState.turn g))
                    },
                GameState.snapshots =
                  (GameState.snapshots g)
                    { Snapshots.boardAfterEvent = Map.empty,
                      Snapshots.boardBeforeEvent = Map.empty,
                      Snapshots.battlefieldWhenTriggered = Map.empty
                    },
                GameState.stored = (GameState.stored g) {StoredEffects.delayedTriggers = surviving}
              }
        )
      rest <- reactions Map.empty Map.empty (fresh <> fromDelayed)
      pure (batch <> rest)

-- CR 603.2 / 603.10: write `triggeredEvent`'s record, filed over the boards the
-- event that fired the ability left, since the ability triggered then and not
-- when this batch is gathered: a watcher state-based actions have since buried
-- saw it, and one that entered since did not. Proved by data/scenarios's
-- aboleth-spawn-copies-an-ability-triggered-by-the-entry-that-killed-it and
-- strict-proctor-ignores-an-ability-that-triggered-before-it-entered, and for
-- `boards`, which CR 603.2d's count reads,
-- roaming-throne-makes-aboleth-spawn-trigger-twice-for-the-entry-that-killed-it.
-- The live board answers for an ability no event fired (a state trigger, a
-- reflexive one).
recordTriggered :: Map.Map EventGroup.EventGroup (Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)) -> Map.Map EventGroup.EventGroup GameState.GameState -> GameState.GameState -> PendingTrigger.PendingTrigger -> GameState.GameState -> GameState.GameState
recordTriggered samples boards before pending gs =
  let event = triggeredEvent samples boards before pending
      firedIn = fmap (LoggedEvent.group . NonEmpty.head) (PendingTrigger.firedBy pending)
      filed = Foldable.foldr Event.fileBoardAfter gs (flip Map.lookup boards =<< firedIn)
   in case flip Map.lookup samples =<< firedIn of
        Nothing -> Event.recordEvent event filed
        Just sample -> Event.recordEventOver sample event filed

-- CR 603.3b's record of one ability triggering: what it hangs on (CR 113.7), its
-- controller as it triggered (CR 603.3a) and WHICH ABILITY it is. Every pending
-- trigger gets one, a SOURCELESS inherent ability included -- the record names a
-- Parun.Types.TriggerSource, so there is no id it lacks. Its attackers are read
-- off the firing event's CR 603.10 sample, as the trigger matched them, and its
-- entrants off the firing event, every member of it for a batch-scoped
-- condition (CR 603.2c).
triggeredEvent :: Map.Map EventGroup.EventGroup (Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)) -> Map.Map EventGroup.EventGroup GameState.GameState -> GameState.GameState -> PendingTrigger.PendingTrigger -> GameEvent.GameEvent
triggeredEvent samples boards gs pending =
  let -- CR 603.6a: the permanent whose entering one member of the firing event
      -- was, by Parun.Engine.Event.Trigger's reading for Yarok, the Desecrated
      -- (docs/decisions/a-silenced-entry-silences-its-departure.md and
      -- docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md).
      entrantOf logged = foldMap (Set.singleton . ZoneChange.object) (Game.enteredBattlefieldChange (LoggedEvent.event logged))
      attackersOf bearer logged = EventBinding.attackCausers (Map.findWithDefault Map.empty (LoggedEvent.group logged) samples) (Map.findWithDefault gs (LoggedEvent.group logged) boards) gs bearer (PendingTrigger.controller pending) (TriggeredAbility.condition (PendingTrigger.ability pending)) (LoggedEvent.event logged)
   in GameEvent.AbilityTriggered
        AbilityTriggered.MkAbilityTriggered
          { AbilityTriggered.source = PendingTrigger.source pending,
            AbilityTriggered.controller = PendingTrigger.controller pending,
            AbilityTriggered.ability = PendingTrigger.ability pending,
            AbilityTriggered.stackObject = PendingTrigger.stackId pending,
            AbilityTriggered.causers = Map.filter (not . Set.null) $ case (PendingTrigger.source pending, PendingTrigger.firedBy pending) of
              (TriggerSource.OfObject bearer, Just fired) ->
                Map.fromList
                  [ (TriggeringMove.Attacking, foldMap (attackersOf bearer) fired),
                    (TriggeringMove.Entering, foldMap entrantOf fired)
                  ]
              (TriggerSource.Sourceless, Just fired) -> Map.singleton TriggeringMove.Entering (foldMap entrantOf fired)
              _ -> Map.empty,
            AbilityTriggered.printed = Event.unrewrittenPending gs pending,
            AbilityTriggered.acquisition = Event.acquisitionOfPending gs pending
          }

-- CR 603.3: reserve the id one triggered ability takes on the stack.
reserve :: PendingTrigger.PendingTrigger -> Game.Type.Game PendingTrigger.PendingTrigger
reserve pending = do
  abilId <- State.state Game.freshObjectId
  pure pending {PendingTrigger.stackId = Just abilId}

-- The id `reserve` gave a pending trigger, or a fresh one for a trigger placed
-- without passing through `reactions`.
stackIdOf :: PendingTrigger.PendingTrigger -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
stackIdOf pending gs = maybe (Game.freshObjectId gs) (\abilId -> (abilId, gs)) (PendingTrigger.stackId pending)

-- `triggeredEvent`'s payload, kept only for an ability whose rider is per-GAME
-- (Parun.Types.TriggerLimit's OncePerGame). A classification of the ABILITY, never
-- of its effect.
perGameRecord :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe AbilityTriggered.AbilityTriggered
perGameRecord gs pending = case TriggeredAbility.limit (PendingTrigger.ability pending) of
  TriggerLimit.Unlimited -> Nothing
  TriggerLimit.PerTurn _ -> Nothing
  TriggerLimit.OncePerGame ->
    Just
      AbilityTriggered.MkAbilityTriggered
        { AbilityTriggered.source = PendingTrigger.source pending,
          AbilityTriggered.controller = PendingTrigger.controller pending,
          AbilityTriggered.ability = PendingTrigger.ability pending,
          AbilityTriggered.stackObject = Nothing,
          AbilityTriggered.causers = Map.empty,
          AbilityTriggered.printed = Event.unrewrittenPending gs pending,
          AbilityTriggered.acquisition = Event.acquisitionOfPending gs pending
        }

-- CR 807.5b: put `pending` on the stack its controller chooses, asked only
-- when they hold priority in another running turn's window and no object on
-- a stack caused it to trigger, the worked turn's offered first and the rest
-- in the order the turns take units (runMarkedUnit); otherwise on the worked
-- turn's (docs/decisions/which-stack-a-grand-melee-trigger-goes-on.md).
-- One put on a parked stack restarts that stack's passes (CR 117.4). An
-- object on a parked stack causes nothing, so only the worked turn's
-- TurnRegisters.stackCaused is read. Parun.GrandMeleeSpec's "CR 807.5b a
-- trigger's controller with priority for several stacks chooses one" proves
-- it.
placeChosen :: PendingTrigger.PendingTrigger -> Game.Type.Game ()
placeChosen pending = do
  gs <- State.get
  let controller = PendingTrigger.controller pending
      holding r = TurnRegisters.turnResume r == TurnResume.InWindow && TurnRegisters.priority r == Just controller
      held = Map.keys (Map.filter holding (GameState.parkedTurns gs))
      caused = Foldable.any ((\x -> Set.member x (TurnRegisters.stackCaused (GameState.turn gs))) . LoggedEvent.group . NonEmpty.head) (PendingTrigger.firedBy pending)
  case Turn.workedMarker gs of
    Just n
      | not (Foldable.null held) && not caused && Foldable.elem controller (Game.stillPlaying gs) -> do
          let offered = n :| (filter (> n) held <> filter (< n) held)
          answered <- Game.choose (Prompt.ChooseTurnMarker (Decide.deciderFor controller gs) controller offered)
          if answered /= n && Foldable.elem answered held
            then do
              State.modify' (workOn answered)
              before <- State.gets (Foldable.length . TurnRegisters.stack . GameState.turn)
              placeOne pending
              after <- State.gets (Foldable.length . TurnRegisters.stack . GameState.turn)
              State.modify' (workOn n)
              Monad.when (after > before) $
                State.modify' (\g -> g {GameState.parkedTurns = Map.adjust (\r -> r {TurnRegisters.passed = Set.empty}) answered (GameState.parkedTurns g)})
            else placeOne pending
    _ -> placeOne pending

-- Put one triggered ability from the ordered batch on the stack. What it hangs
-- on decides how: an ability BORNE by an object goes through placeBorne, where
-- every step is keyed to that object -- CR 113.7's reserved source binding, and
-- the fillableModes/legalSets pair. A sourceless ability has no such object.
placeOne :: PendingTrigger.PendingTrigger -> Game.Type.Game ()
placeOne pending = Game.byStackObject $ do
  -- CR 801.16: the ability is an object its controller controls, and a
  -- continuous effect without which it would not have triggered is part of
  -- the loop too (Trigger.loopShapers). Only a game using limited range reads
  -- the stamp, so only one looks the effects up.
  gs <- State.get
  let shapers = if GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs)) == RangeOfInfluence.unlimited then [] else Trigger.loopShapers pending gs
  State.put (Foldable.foldr Game.involve gs (PendingTrigger.controller pending : shapers))
  case PendingTrigger.source pending of
    TriggerSource.Sourceless -> placeSourceless pending
    TriggerSource.OfObject srcId -> placeBorne srcId pending

-- Put one sourceless triggered ability on the stack: placeOne's arm for EVERY
-- TriggerSource.Sourceless entry -- CR 726.2's, 727.2's, 702.179d's, 729.1's and
-- 901.8's abilities, which the rulebook writes out and no object bears.
--
-- Single mode, no targets, so the mode is selected outright with no prompt --
-- licensed by each such rule fixing its ability's full text, not by anything
-- general about sourceless triggers. An inherent ability with a real choice in
-- it would have to prompt here. The chosen modes ride under the reserved
-- chosenModes slot, which Stack.resolveTop's OfInherentTrigger arm reads.
placeSourceless :: PendingTrigger.PendingTrigger -> Game.Type.Game ()
placeSourceless pending = do
  gs <- State.get
  let controller = PendingTrigger.controller pending
      ability = PendingTrigger.ability pending
      provided = PendingTrigger.bindings pending
      (abilId, gs1) = stackIdOf pending gs
      (ts, gs2) = Game.freshTimestamp gs1
      modeCount = Seq.length (Modal.Type.modes (TriggeredAbility.modal ability))
      -- take, not [0 .. modeCount - 1]: a ModeIndex counts in Natural, and
      -- Natural subtraction underflows when there are no modes at all.
      allModes = Seq.fromList (fmap ModeIndex.MkModeIndex (take modeCount [0 ..]))
      bindings = Binding.setYou controller (Map.union provided (Binding.fromChoices Map.empty Nothing allModes))
      obj =
        ( Object.newSettled
            controller
            ( Source.OfInherentTrigger
                InherentTriggerSource.MkInherentTriggerSource
                  { InherentTriggerSource.controller = controller,
                    InherentTriggerSource.ability = ability
                  }
            )
            Zone.Stack
            ts
        )
          { Object.bindings = bindings
          }
  State.put (Game.putOnStack (PendingTrigger.since pending) abilId gs2 {GameState.objects = Map.insert abilId obj (GameState.objects gs2)})

-- Put one object-borne triggered ability on the stack as a fresh OfTrigger
-- object, choosing its mode(s) and their targets as it is placed (CR 603.3d).
-- Mirrors Cast.castSpell's cast-time flow: CR 700.2b's mode choice, forced and
-- unprompted exactly when the fillable modes are no more than the selection
-- demands, then CR 603.3d's targets. data/scenarios/modal's Aether Channeler
-- scenarios prove a real choice is really asked. CR 603.3c/700.2b: if no mode is chosen, the
-- ability is removed from the stack -- the trigger-only half of the rule, a SPELL
-- that can't choose a mode never being offered for casting (CR 700.2a). The
-- guard precedes the mode prompt.
placeBorne :: ObjectId.ObjectId -> PendingTrigger.PendingTrigger -> Game.Type.Game ()
placeBorne srcId pending = do
  gs <- State.get
  let controller = PendingTrigger.controller pending
      ability = PendingTrigger.ability pending
      (abilId, gs1) = stackIdOf pending gs
      (ts, gs2) = Game.freshTimestamp gs1
      decider = Decide.deciderFor controller gs
      -- CR 603.2/603.3d: the event's own bindings are known before a target is
      -- chosen, so a slot saying "that player controls" is baked before either
      -- the mode gate or the target prompt reads it. Baked HERE and not stored:
      -- the stack object keeps the printed ability, and CR 608.2b's re-check
      -- bakes again from the same bindings.
      modal = Target.bakeModal (Binding.playerSlots (PendingTrigger.bindings pending)) (TriggeredAbility.modal ability)
      -- The rest of the same sentence. A slot that reads a bound OBJECT (Harness
      -- the Storm's "the same name as that spell") cannot be baked, the answer
      -- depending on the candidate; nor can a CR 202.3 computed bound that reads
      -- the event's own amount (Venerable Warsinger's "where X is the amount of
      -- damage this creature dealt to that player"), which is a number the
      -- candidate is compared against. So the whole environment is handed to the
      -- matcher instead, and to the mode gate as well as the target prompt, both
      -- of which would otherwise see an empty map and admit nothing.
      bound = PendingTrigger.bindings pending
      -- CR 601.2c's number of targets, at the value of X this ability reads.
      -- Zero for almost every trigger: CR 601.2b's announcement is made while
      -- casting a spell or activating an ability, and a triggered ability is
      -- neither.
      --
      -- CR 107.3m is one exception: an object's
      -- enters-the-battlefield triggered ability reads the X announced for the
      -- spell that became that object, "although the value of X for that
      -- permanent is 0" -- so the same permanent's other abilities keep reading
      -- zero, which is what makes the case on the CONDITION the rule's own
      -- boundary rather than a convenience. Object.announcedX carries the
      -- number across the move (Parun.Engine.Event.Core.changeZoneAttaching), and is
      -- Nothing for a permanent no cast X stands behind -- a token copy, or a
      -- permanent put onto the battlefield by an effect.
      --
      -- Parun.TargetSpec's "CR 107.3m a trigger's target count reads the X
      -- announced for the spell that became the permanent" is the proof, and
      -- Parun.CardSpec's CR 603.3d lint admits an announced-X count on exactly
      -- this shape of ability.
      --
      -- A slot counted by a COMPUTED number needs none of this: its Quantity is
      -- read off the board against `srcId`, CR 113.7's source of this ability,
      -- which is what lets Mogis's Marauder's devotion count a trigger's
      -- targets.
      --
      -- CR 702.37f and CR 702.168e are another: a permanent's turned-face-up
      -- ability reads the X chosen as the morph or disguise special action was
      -- taken, which Parun.Engine.Event.Binding.eventBindings binds off the event
      -- itself. The same binding reaches the ability object below, so its
      -- effects read the number too. the scenario
      -- data/scenarios/face-down/cr-702-168e-aurelia-s-vindicator-exiles-up-to-the-x-paid-to-turn-it-face-up.json
      -- is the proof.
      --
      -- CR 107.3i is the third: a "when you cast this spell" ability is an
      -- instance of X on the spell itself, so it reads the X the spell
      -- announced (Genesis Hydra), off the spell's own bindings since the
      -- spell is still on the stack as the ability triggers. Read again as the
      -- ability resolves (Stack.rereadCastX).
      --
      -- CR 107.3e is the fourth: a "when you cycle this card" ability reads
      -- the X announced for the cycling cost, which
      -- Parun.Engine.Event.Binding.eventBindings binds off the discard.
      -- data/scenarios/rampaging-war-mammoth-* are the proof.
      inheritedX = case TriggeredAbility.condition ability of
        TriggerCondition.Enters (EntersTrigger.MkEntersTrigger ActingPermanent.Self _ _ _) -> Game.announcedXOf srcId gs
        TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.MkTurnedFaceUpTrigger ActingPermanent.Self _) -> Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX bound)
        TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self _ _ _) -> Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX bound)
        TriggerCondition.SpellCast (SpellCast.MkSpellCast ActingPermanent.Self _ _ _ _ _ _ _ _) -> Maybe.fromMaybe 0 (Game.lookupObject srcId gs >>= Binding.amountOf Binding.variableX . Object.bindings)
        _ -> 0
      -- CR 107.3m: an enters-the-battlefield triggered ability's effects read
      -- the X announced for the spell that became its source, as its target
      -- count does (inheritedX), and 0 where no cast X stands behind the
      -- permanent; CR 107.3i's cast trigger reads the spell's. Nothing for
      -- every other trigger, so a delayed ability's captured X (CR 107.3n) is
      -- not overwritten. data/scenarios' Genesis Hydra case proves the cast
      -- trigger's.
      enteredX = case TriggeredAbility.condition ability of
        TriggerCondition.Enters (EntersTrigger.MkEntersTrigger ActingPermanent.Self _ _ _) -> Just inheritedX
        TriggerCondition.SpellCast (SpellCast.MkSpellCast ActingPermanent.Self _ _ _ _ _ _ _ _) -> Just inheritedX
        _ -> Nothing
      -- CR 700.2b: a mode an earlier choice bars "can't be chosen", like an
      -- unfillable one, so CR 603.3c removes an ability left with none. A
      -- source gone before placement answers from its last known information
      -- (CR 113.7a), which data/scenarios' demonic-pact-dying-before-its-trigger-is-placed-still-bars-its-chosen-mode
      -- proves. ThisTurn bars a mode stamped with this turn's number, so a
      -- cleanup step's trigger (CR 514.3a) still sees it, as data/scenarios'
      -- monument-to-endurance-offers-each-mode-once-a-turn-and-again-next-turn
      -- proves.
      remembered = Target.rememberedModes memoryKey modal srcId gs
      -- CR 612.1 / 607.5: a text change rewrites the ability, not which ability
      -- it is, and an ability copied again is a new one, which data/scenarios/copy's
      -- cr-607-5-a-silent-hallcreeper-copying-another-has-every-mode-again proves.
      memoryKey = fmap StackedAbility.Triggered (Projection.triggeredAbilityKey srcId gs ability)
      -- Unprinted: an enters trigger's target filter reading CR 107.3m's X
      -- through Operand.AmountInSlot, which this gate, judging `bound` without
      -- the inherited X, would refuse; Parun.CardSpec's "CR 107.3m no card
      -- reads an enters trigger's X in its target filter" keeps it out of card
      -- data.
      legal = Set.difference (Target.fillableModes StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) bound srcId Map.empty modal gs) remembered
      -- CR 603.3c: the instruction as the modes are announced, with its
      -- condition and its computed ceiling read then (Modal.settle). The ceiling
      -- reads the X inherited above, so The Ruinous Wrecking Crew's "choose up to
      -- X" counts the X its spell announced, which
      -- data/scenarios/the-ruinous-wrecking-crew-chooses-up-to-the-x-its-spell-announced.json
      -- proves.
      seed = Map.unionWith Binding.mergeBinding (Binding.fromChoices Map.empty enteredX Seq.empty) bound
      selection =
        Modal.settle
          (Condition.holds (Projection.fullView gs) (Target.slotContext (TriggeredAbility.name ability) (Just controller) False seed (Game.acquisitionFor (TriggeredAbility.name ability) srcId gs) srcId Nothing gs) gs srcId)
          (Just . Target.countingBy (TriggeredAbility.name ability) (Just controller) seed srcId gs)
          (Modal.Type.selection modal)
      obj =
        Object.newSettled
          controller
          ( Source.OfTrigger
              TriggeredAbilitySource.MkTriggeredAbilitySource
                { TriggeredAbilitySource.source = srcId,
                  TriggeredAbilitySource.ability = ability,
                  -- CR 603.7a's creation moment, for a delayed entry's firing
                  -- and Nothing for every other trigger. The one thing on the
                  -- stack that tells the two apart (CR 701.27g).
                  TriggeredAbilitySource.createdAt = PendingTrigger.createdAt pending,
                  -- CR 113.7a's frozen declarations, as the ability triggered.
                  TriggeredAbilitySource.delayed = PendingTrigger.delayed pending,
                  -- CR 607.5: the pair the ability belongs to, as it goes on the
                  -- stack. A delayed one belongs to none of the source's.
                  TriggeredAbilitySource.acquisition = Event.acquisitionOfPending gs pending,
                  TriggeredAbilitySource.printed = Projection.unrewrittenTriggeredAbility srcId gs ability
                }
          )
          Zone.Stack
          ts
  State.put (Game.putOnStack (PendingTrigger.since pending) abilId gs2 {GameState.objects = Map.insert abilId obj (GameState.objects gs2)})
  -- CR 701.20a: a card whose reveal caused this ability to trigger stays revealed
  -- until the ability leaves the stack. Proven by the scenario
  -- cr-702-94b-lasting-reveal-the-miracle-card-stays-revealed-while-its-trigger-is-on-the-stack.
  Foldable.for_ (foldMap (fmap LoggedEvent.event . NonEmpty.toList) (PendingTrigger.firedBy pending)) $ \event -> case event of
    GameEvent.Revealed revealed -> Foldable.traverse_ (Event.stampReveal (RevealWindow.WhileOnStack abilId)) (Event.revealedObjects revealed gs2)
    _ -> pure ()
  -- CR 700.2b: forced when there is nothing to choose, prompted otherwise.
  -- Sorted on the way in, for Cast.castProposed's reason (CR 608.2c, 700.2d).
  --
  -- Where a mode's targets read another mode's, a selection whose modes'
  -- targets admit no announcement together "can't be chosen" either
  -- (Target.announceableSelections): Shadrix Silverquill's pairs when every
  -- mode can target only one player. It is asked of the selections, so one
  -- left forces it and none removes the ability.
  --
  -- An answer Modal.selectionSatisfiedBy refuses is RE-ASKED, for the reason
  -- the target announcement below gives: a trigger has no `before` for CR
  -- 601.2e's rewind. Bounded the same way, keyed on the answer narrowed to
  -- `legal` and cut one past the most the instruction allows, a finite set.
  let announceable = Target.announceableSelections StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) controller seed srcId modal legal selection gs
      askModes rejected = do
        answer <- fmap Seq.sort (Game.choose (Prompt.ChooseModes decider controller abilId legal selection))
        if Modal.selectionSatisfiedBy legal selection answer && Foldable.all (Foldable.elem answer) announceable
          then pure (Just answer)
          else
            let key = Seq.take (Natural.toIntSaturating (Maybe.fromMaybe (Natural.length legal) (Modal.mostOf selection) + 1)) (Seq.filter (\y -> Set.member y legal) answer)
             in if Set.member key rejected
                  then pure Nothing
                  else askModes (Set.insert key rejected)
      -- CR 700.2b: "choose one at random" -- one of the selections the
      -- controller could have announced, each equally likely, drawn by its
      -- position before the targets are announced (CR 603.3d; Summon: Magus
      -- Sisters's ruling). Still the controller choosing modes (its ruling, "you
      -- choose a mode at random"), so the dilemma below is faced (CR 700.17).
      drawModes offered =
        fmap
          (>>= \n -> Seq.lookup (Natural.toIntSaturating n - 1) (Seq.fromList offered))
          (Game.drawAmong (Prompt.RandomNumber 1 . Foldable.maximum) [1 .. Natural.length offered])
  answeredModes <- case announceable of
    _ | not (Modal.selectionPossible legal selection) -> pure Nothing
    Just [] -> pure Nothing
    Just [only] -> pure (Just only)
    _ -> case Modal.forcedSelection legal selection of
      Just forced -> pure (Just forced)
      Nothing
        | Modal.drawsModes selection -> drawModes (Maybe.fromMaybe (Modal.selections legal selection) announceable)
        | otherwise -> askModes Set.empty
  case answeredModes of
    -- CR 603.3c: no selection satisfies the instruction, or none was made.
    Nothing -> State.modify' (Game.cease abilId)
    -- CR 603.3c: "If no mode is chosen, the ability is removed from the stack",
    -- which only an instruction whose floor is zero admits.
    Just chosenModes | Seq.null chosenModes -> State.modify' (Game.cease abilId)
    Just chosenModes -> do
      -- CR 700.17: the controller faced a dilemma.
      Monad.when (Modal.facesDilemma chosenModes modal) $
        State.modify' (Event.recordEvent (GameEvent.Instructed (Instructed.MkInstructed InstructedAct.FaceDilemma (Just controller) abilId)))
      -- CR 700.2b: drawn at random, whether or not one selection alone was legal.
      Monad.when (Modal.drawsModes selection) $
        State.modify' (Event.recordAct PlayerAction.ChooseModeAtRandom controller)
      -- Remembered as chosen, before targets: a mode chosen for an instance
      -- that never resolves still counts (Demonic Pact's rulings), which
      -- data/scenarios' demonic-pact-counts-a-mode-chosen-for-a-countered-trigger
      -- proves.
      State.modify' (Target.rememberModes memoryKey modal srcId chosenModes)
      -- CR 603.3d: targets for the chosen mode(s) only, chosen as the ability is
      -- placed. A mode with no target slots asks nothing. Offered, announced
      -- and judged against `seed`, so a slot's bound reads the X CR 107.3m
      -- inherits (Dune Drifter's "mana value X or less"), which
      -- data/scenarios/dune-drifter-returns-a-card-up-to-the-x-its-spell-announced.json
      -- proves.
      let slots = Target.announcedSlots controller srcId gs (Modal.modesTargetSlots chosenModes modal)
          sets = Target.legalSets StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) False seed srcId slots gs
          -- CR 603.3d's "identical to the process ... listed in rules 601.2c-d",
          -- and 601.2c's single announcement: an answer whose slots read each
          -- other is judged WHOLE, exactly as a cast's is
          -- (Target.selectionLegal's third conjunct) and a copy's re-target is
          -- (Resolve.chooseNewTargetsFor). Itzquinth's victim slot excludes
          -- whatever its dealer slot names, and the offer is the union over the
          -- dealer's candidates, so membership in `sets` alone would admit one
          -- Dinosaur in both slots.
          --
          -- RE-ASKED rather than reversed. CR 603.3d imports rules 601.2c-d and
          -- stops there, so 601.2e's return-to-before-the-proposal is not the
          -- trigger's remedy, and CR 734.2's redo has no priority holder to hand
          -- the action back to. The rule's own removal is the `selectionPossible`
          -- branch above -- "no legal choices CAN be made", which is a question
          -- about the board and not about the answer.
          --
          -- `rejected` bounds the recursion, Combat.attemptAttackDeclaration's
          -- shape: a pure `Prompt r -> r` decider repeats its answer, so a repeat
          -- is not re-asked a second time. What it degrades to is removal from
          -- the stack, which is NOT CR 603.3d's own: that rule removes an ability
          -- for which "no legal choices can be made", a question about the board
          -- and the `selectionPossible` branch above. This is a decider that will
          -- not make one, and announcing on their behalf is the one thing this may
          -- not do. Such an interpreter costs exactly one extra prompt.
          --
          -- Keyed on the answer NARROWED TO THE OFFER, which is what makes the
          -- recursion terminate: Recipient is unbounded and chooseTargets does not
          -- validate, so an interpreter naming a fresh object id every call never
          -- repeats and the raw answer bounds nothing. `sets` is finite, so the
          -- narrowed key is drawn from a finite set. attemptAttackDeclaration's
          -- posture again -- it keys on the declaration it filtered to
          -- `candidates` rather than on the raw answer. TargetSpec's "CR 603.3d an
          -- announcement outside the offer, made afresh each time, is refused
          -- rather than asked forever" is the proof.
          --
          -- The KEY only. What is judged and what is recorded are still the raw
          -- answer: CR 601.2c makes an announcement naming something unoffered
          -- illegal rather than short, so narrowing what is judged would silently
          -- drop a target instead of asking again, and would drop the card
          -- Target.drawFromPiles legitimately draws out of a pile and outside the
          -- slot's own set.
          --
          -- Judged against `gs`, the board `sets` was offered from, so the offer
          -- and this check cannot disagree about one announcement.
          --
          -- The WHOLE of Target.selectionLegal, which is what CR 603.3d's import
          -- of rules 601.2c-d asks for: the announced count against the slot's
          -- own range, per-slot membership for every slot, and the joint check.
          -- The cast road (Cast.castProposed) and the activation road
          -- (Activate.activateAbility) ask the same three.
          --
          -- Implementation-defined: a card CR 406.4's draw picked out of a
          -- face-down pile here is shown to nobody. The rule orders a reveal
          -- only for casting and activating.
          attempt rejected = do
            (chosen, _, seats) <- Target.chooseTargets (TriggeredAbility.name ability) controller abilId srcId seed inheritedX slots sets
            if Target.selectionLegal StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) seed srcId inheritedX slots sets chosen gs
              then pure (Just (chosen, seats))
              else
                let key = Map.intersectionWith Set.intersection chosen sets
                 in if Set.member key rejected
                      then pure Nothing
                      else attempt (Set.insert key rejected)
      answered <- attempt Set.empty
      case answered of
        -- CR 603.3d: a required choice with no legal answer forthcoming.
        Nothing -> State.modify' (Game.cease abilId)
        Just (chosen, seats) -> do
          -- CR 603.3d / 601.2d: the division among the targets just fixed, of a
          -- total that may be the X CR 107.3m inherits (Broodlord), which
          -- data/scenarios/broodlord-distributes-the-x-its-spell-announced-among-other-creatures.json
          -- proves.
          announcedDivisions <- Target.announceDivision (TriggeredAbility.name ability) controller abilId srcId seed slots seats chosen
          case announcedDivisions of
            Nothing -> State.modify' (Game.cease abilId)
            Just divisions -> do
              -- CR 113.7: the ability's SOURCE is bound under the reserved slot as it
              -- is placed, so "this creature" resolves as an ordinary slot read even
              -- after the source has left. CR 603.7c: a delayed ability's CAPTURED
              -- environment (its "it") rides alongside the choices made now, and the
              -- two DO collide, the captured environment carrying the arming spell's
              -- OWN reserved slots. Binding.mergeBinding is left-biased per FIELD, so
              -- placement-time bindings must be the LEFT argument; backwards, the
              -- arming spell's mode or X wins. unionWith, not Map.union, which would
              -- drop the whole captured entry.
              --
              -- CR 702.165d: the source's copiable values are stamped too, since what
              -- a backup ability grants is determined as the ability is put on the
              -- stack. Off its last known information when the source is already
              -- gone (CR 113.7a).
              --
              -- CR 603.3's object is stamped too, under the thisAbility slot
              -- Parun.Engine.Activate fills for CR 602.2a's, so "if this is the second
              -- time this ability has resolved this turn" reads this object's Source.
              -- Inserted over the captured environment, whose thisAbility names the
              -- ability that armed a delayed trigger rather than the trigger itself.
              --
              -- CR 201.5a / 608.2h: a granted ability's granter too, as
              -- Activate.activateAbility binds it (Referent.granterReferredTo).
              --
              -- Unprinted: a triggered target slot whose Filter reads the seat
              -- announcing it (SlotChooser.slot) would need that seat stamped
              -- here for CR 608.2b, as the cast and activation roads do
              -- (Target.stampChoosers); Parun.CardSpec's "no card writes a
              -- chooser's seat binding on a triggered ability" keeps it out of
              -- card data.
              let placedSource = maybe (Projection.copiableCharacteristics srcId gs) LastKnown.copiable (Game.lastKnownOf srcId gs)
              State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = maybe id Binding.setGranter (Referent.granterReferredTo (PendingTrigger.delayed pending) (Right (PendingTrigger.ability pending))) (Binding.setThisAbility abilId (Binding.setPlacedSourceCopy placedSource (Binding.setYou controller (Binding.setTriggerSource srcId (Map.unionWith Binding.mergeBinding (Target.stampDefendingPlayers srcId slots chosen g (Binding.setDivisions divisions (Binding.fromChoices chosen enteredX chosenModes))) (PendingTrigger.bindings pending))))))}) abilId (GameState.objects g)})
              -- CR 601.2c through CR 603.3d: each chosen object became a target, which
              -- is what CR 702.21a's ward watches. Raised only on an announcement the
              -- joint check accepted, so a re-asked answer never made anything a
              -- target.
              announced <- State.get
              Event.becameTarget announced abilId StackObjectKind.TriggeredAbility controller Nothing (Target.playerChose slots chosen) chosen
              Event.selectedAtRandom announced (Target.drewTargets slots seats chosen)
              -- CR 700.13: and putting it on the stack may be a crime.
              Event.committedCrime announced abilId controller chosen
              -- CR 603.3: the ability is on the stack, its targets announced, which
              -- Grip of Chaos's "a spell or ability is put onto the stack" watches
              -- (TriggerCondition.PutOntoStack). placeSourceless records none: no
              -- inherent ability targets, and Grip's is the one printing.
              State.modify' (Event.recordEvent (GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack controller abilId)))

-- CR 101.4 / 603.3b: the players who control a pending trigger, active player
-- first and then the rest in turn order, grouped by controller because the
-- within-controller ORDER is itself a choice. A departed seat is not in the APNAP
-- order at all (CR 101.4 with CR 102.1) and CR 800.4d keeps its triggers off the
-- stack; seating being the permanent roster, the filter below enforces both.
apnapPlayers :: GameState.GameState -> [PendingTrigger.PendingTrigger] -> [PlayerId.PlayerId]
apnapPlayers gs pending =
  let rotated = Game.apnapOrder gs
      playing = Game.stillPlaying gs
      controls pid = Foldable.elem pid playing && Foldable.any (\pt -> PendingTrigger.controller pt == pid) pending
   in filter controls rotated

-- CR 603.3b: APNAP across controllers, and within one controller's set, that
-- player's chosen order. Asked only when they control two or more.
--
-- CR 805.7: under the shared team turns option a whole team's triggers are one
-- set, in any order its players choose, interleaved. CR 805.2 makes the team's
-- primary player the one asked, since a disagreement is theirs to settle.
orderPending :: [PendingTrigger.PendingTrigger] -> Game.Type.Game [PendingTrigger.PendingTrigger]
orderPending pending = do
  gs <- State.get
  groups <- traverse (orderFor gs pending) (List.groupBy (Turn.sharesTurn gs) (apnapPlayers gs pending))
  pure (Foldable.concat groups)

orderFor :: GameState.GameState -> [PendingTrigger.PendingTrigger] -> [PlayerId.PlayerId] -> Game.Type.Game [PendingTrigger.PendingTrigger]
orderFor gs pending team = do
  let mine = filter (\pt -> Foldable.elem (PendingTrigger.controller pt) team) pending
      entries = fmap entryOf mine
  case team of
    member : _ | Foldable.length mine >= 2 && not (interchangeable entries) -> do
      let orderer = Game.primaryOf gs member
          decider = Decide.deciderFor orderer gs
      answer <- Game.choose (Prompt.OrderTriggers decider orderer entries)
      pure (Game.permute mine answer)
    _ -> pure mine

-- CR 603.3b: is every permutation of this batch the same game, so that the prompt
-- is a question with one answer? The entries must be EQUAL -- one ability of one
-- source, the discriminator Parun.Types.TriggerEntry carries -- but equality alone
-- is NOT enough, and that is the trap: CR 603.2c fires one trigger per entrant,
-- so Aether Flash watching two creatures enter contributes two EQUAL entries
-- whose bindings name different creatures, and CR 117.3b hands priority back
-- between the two resolutions. So the ability must also be order-inert: nothing
-- about it may be decided as it is placed, and nothing it does may read what a
-- sibling has already done.
interchangeable :: [TriggerEntry.TriggerEntry] -> Bool
interchangeable entries = case entries of
  [] -> True
  entry : rest -> Foldable.all (== entry) rest && orderInert (TriggerEntry.ability entry)

-- CR 603.3b: may a batch of EQUAL entries of this ability be put on the stack in
-- the engine's canonical order without asking? Five conditions -- no intervening
-- "if" (CR 603.4), which is re-checked as the ability resolves; one mode and a
-- ChooseExactly 1 selection, so CR 603.3c / 700.2b has nothing to announce; no
-- target slots, CR 603.3d importing CR 601.2c; the mode reads NO slot but a
-- number it worked out itself (Resolve.outsideSlots), as Sanctum of Stone Fangs
-- reads its X; and that answer is complete (Resolve.slotsAreExhaustive), which
-- is where an opcode carrying a nested payload has to be caught. Reading no
-- other slot AT ALL rather than "no slot that varies across the batch" is
-- deliberately conservative -- Binding.you and Binding.triggerSource are
-- constant across a batch of equal entries -- so do not widen it without a card
-- that needs the width. Not a case on any effect's IDENTITY.
orderInert :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
orderInert ability =
  let modal = TriggeredAbility.modal ability
   in Maybe.isNothing (TriggeredAbility.intervening ability)
        && Modal.Type.selection modal == ModeSelection.ChooseExactly 1
        && case Foldable.toList (Modal.Type.modes modal) of
          [mode] ->
            Map.null (Mode.targetSlots mode)
              && Set.null (Resolve.outsideSlots mode)
              && Foldable.all Resolve.slotsAreExhaustive (Mode.allEffects mode)
          _ -> False

-- What one pending trigger looks like to the player asked for CR 603.3b's order:
-- its source and WHICH ABILITY it is. Passing the ability THROUGH is not the
-- rules core reading it -- nothing here cases on what the ability does. Its
-- name is shown as written (Binding.asWritten), so two granters' grants of one
-- rider ability are equal entries, as their words are.
entryOf :: PendingTrigger.PendingTrigger -> TriggerEntry.TriggerEntry
entryOf pending =
  let ability = PendingTrigger.ability pending
   in TriggerEntry.MkTriggerEntry
        { TriggerEntry.source = PendingTrigger.source pending,
          TriggerEntry.ability = ability {TriggeredAbility.name = Binding.asWritten (TriggeredAbility.name ability)}
        }

-- CR 612.7 / 108.1: ask the interpreter, once per filter, for the reference
-- face names each live name grant's filter admits (Projection.referenceQueries),
-- and remember them in Bookkeeping.referenceNames for the projection, which
-- cannot ask. Asked, not chosen: nobody decides what the reference says, so CR
-- 104.4b's tallies do not restart. The reference does not change during a
-- game, so a filter is never asked about again. A grant is gathered while its
-- source is on the battlefield, whatever that source is attached to, so the
-- answer is in hand from the first settle after the source arrives.
learnReferenceNames :: Game.Type.Game ()
learnReferenceNames = do
  gs <- State.get
  let unasked = Set.filter (\x -> Map.notMember x (Bookkeeping.referenceNames (GameState.bookkeeping gs))) (Projection.referenceQueries gs)
  Foldable.for_ unasked $ \predicate -> do
    names <- Game.ask (Prompt.ReferenceNames NameReading.OffStack predicate)
    State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.referenceNames = Map.insert predicate (Set.fromList names) (Bookkeeping.referenceNames (GameState.bookkeeping g))}})

-- CR 117.5's settle, discarding the report; `performSettle` below is the same act.
settleForPriority :: Game.Type.Game ()
settleForPriority = Monad.void performSettle

-- settleForPriority, answering the settle's last Snapshot with the state it was
-- taken of where nothing since has written a field a snapshot reads
-- (settlePasses), for the menu at the grant after it (priorityDecision).
settleHanding :: Game.Type.Game (Maybe (Snapshot.Snapshot, GameState.GameState))
settleHanding = snd <$> performSettleHanding

-- CR 117.5: each time a player would receive priority, sweep expired "for as
-- long as" effects, perform state-based actions, then -- on a pass that performed
-- none -- put triggered abilities on the stack, repeating until none of the three
-- does anything. Every pass also pays a sample of derived state for each rule
-- that stores what a projection answers live -- Sba.sampleWorldSince for CR 704.5k,
-- Event.sampleControl for CR 603.2, Exile.accrueLookers for CR 406.3,
-- Summoning.checkControlContinuity for CR 302.6, Combat.removeChanged for CR 506.4,
-- Ring.endOnControlChange for CR 701.54a, PlayerEffect.sampleTurnOrder for CR
-- 101.4.
--
-- CR 704.3 makes "whenever a player would get priority" the coarsest moment
-- anything outside a resolution could observe CR 611.2b's condition, so
-- settling here (and after each instruction, Resolve.Effect.applyEffectWith) is
-- indistinguishable from checking continuously. The sweep runs FIRST, before the
-- SBA check: a "for as long as you control this" effect ending (Master Thief)
-- returns a permanent to another player's control, and CR 704.5j's legend rule
-- must see the post-sweep control. It REPORTS whether it acted or placed a
-- trigger, which is what `cleanupException` (CR 514.3a) asks about.
--
-- Ends by closing CR 701.20a's window for a revealed card whose ability was not
-- put on the stack: a player would receive priority now.
--
-- In Grand Melee the log scanned is the worked turn's, so a trigger goes on the
-- stack of the turn in which its event happened unless CR 807.5b lets its
-- controller choose (placeChosen;
-- docs/decisions/which-stack-a-grand-melee-trigger-goes-on.md).
performSettle :: Game.Type.Game Bool
performSettle = fst <$> performSettleHanding

-- performSettle, with settleHanding's snapshot. Closing a reveal window writes
-- only Object.revealed, which no module in a Snapshot's import closure reads.
performSettleHanding :: Game.Type.Game (Bool, Maybe (Snapshot.Snapshot, GameState.GameState))
performSettleHanding = do
  settled <- Departure.countingPasses settlePasses
  State.modify' (Event.closeReveal RevealWindow.UntilPriority)
  pure settled

-- performSettle's passes, each counted (Departure.checkAfterPass).
--
-- Also answers the last pass's state-based action Snapshot, with the state it
-- was taken of, where `readsLike` holds from there to the settle's end; the CR
-- 603.8 scan reads it where `readsLike` holds up to the scan.
settlePasses :: Game.Type.Game (Bool, Maybe (Snapshot.Snapshot, GameState.GameState))
settlePasses = do
  -- CR 612.7: FIRST, so every state-based action and state trigger below reads
  -- a name grant's whole reference.
  learnReferenceNames
  -- CR 614.1c: an as-enters rewrite that ran an effect queued it, Event being
  -- unable to run one. Drained FIRST, so the effects land before the SBA pass --
  -- Monstrous War-Leech's mill decides what CR 704.5f then reads.
  Resolve.runEntryEffects playSubgame (const True)
  -- A fence: Resolve.applyEffectWith drains every shuffle a search left.
  Common.runPendingShuffles
  -- CR 701.23h: one effect's searches of a library are one, and no effect
  -- outlasts its resolution (Doomsday's shuffles nothing).
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.openSearches = Seq.empty}})
  swept <- Expiry.sweepConditional Nothing
  State.modify' (WaitingPeriod.sample Nothing)
  -- CR 610.3's second one-shot effect, Palace Jailer's and Banisher Priest's
  -- alike: a return zone change is not something an Expiry sweep can perform.
  returned <- MoveDuration.returnDue (Resolve.settleWith playSubgame)
  -- CR 610.4's second one-shot effect, the phasing twin of the return above.
  phasedIn <- State.state Phasing.phaseInDue
  -- CR 800.4c, checked here for CR 704.3's reason and not because it is a
  -- state-based action -- that rule says it is not. AFTER the two above, each
  -- of which can be what ends a control-changing effect: the conditional sweep
  -- drops a CR 611.2b duration outright, and a return moves a permanent a
  -- CR 613.1b grant is derived from. Before the SBA pass, so CR 704.5m reads the
  -- board the exile leaves rather than an Aura still attached to a permanent
  -- that has gone.
  orphaned <- Departure.exileOrphanedByEndedControl
  -- CR 702.145c/d/f/g, checked here for CR 704.3's reason and not because they are
  -- state-based actions -- CR 702.145c and CR 702.145f say they are not, and CR
  -- 704.5 lists neither of the others. Before the SBA pass, since turning a
  -- permanent over changes its power and toughness.
  --
  -- One whole-board projection serves it and the two passes after it, each
  -- reprojecting only once a pass before it has written; a pass reporting False
  -- has written nothing. The state-based action check reads it too, where
  -- `projectsLike` holds up to there.
  board0 <- State.gets Projection.projectBoard
  dayNight <- Daytime.settle (fst board0)
  -- CR 701.27i: the sweep's "as this transforms" effects, before CR 704.5m.
  Monad.when dayNight (Resolve.runReplacementEffects playSubgame)
  board1 <- if dayNight then State.gets Projection.projectBoard else pure board0
  -- CR 702.131b / 702.195a, checked here for CR 704.3's reason and not because
  -- they are state-based actions -- rule 704.5 lists neither. Before the SBA pass,
  -- since a mark granted here turns on the "as long as you have" clauses that read
  -- it. CR 702.131d / 702.195c's trigger check is Trigger.battlefieldCandidates'.
  designated <- PlayerDesignation.settle (fst board1)
  -- Also before the SBA pass: a permanent that just became world must be stamped
  -- before CR 704.5k reads the clock. No reason to loop.
  board2 <- if designated then State.gets Projection.projectBoard else pure board1
  projected <- State.get
  Sba.sampleWorldSince (fst board2)
  -- Before placePendingTriggers, whose CR 603.3b order is the turn order.
  -- Stamp-only, and a departure the SBA pass makes is seen on the pass it
  -- forces.
  State.modify' PlayerEffect.sampleTurnOrder
  -- Unlike the other samples here it MAKES WORK: a GameEvent.ControlChanged
  -- it mints has to be scanned, so it runs before placePendingTriggers and joins
  -- the recursion guard below.
  sampledControl <- Event.sampleControl
  -- CR 406.3's continuing look, sampled off the control the line above just
  -- read and for the same reason it is sampled: nothing announces a control change a
  -- grant could hang on. Stamp-only, so its position among the passes does not
  -- matter -- a change any later step here makes is seen on the next pass, and a
  -- pass on which nothing acted is one on which control did not move.
  State.modify' Exile.accrueLookers
  -- CR 401.6's revealed top card and CR 400.2's cards seen in a hand, sampled
  -- for accrueLookers' reason: nothing announces that a card stops being shown.
  -- Stamp-only, so its position does not matter either.
  State.modify' Event.settleShown
  -- CR 702.95e, checked here for CR 704.3's reason and not because it is a
  -- state-based action -- rule 704.5 lists it nowhere, rule 702.95a giving the
  -- pairing its own duration. BEFORE the SBA pass, unlike the three samples
  -- below: a pairing ending turns off the continuous effects that read it, so a
  -- creature that was only alive at its paired size must die on THIS pass rather
  -- than survive to the next. Inside the recursion guard for the same reason as
  -- PlayerDesignation.settle -- an ending makes work.
  unpaired <- Soulbond.endWhenBroken
  -- CR 702.158b, checked here for CR 704.3's reason and not because it is a
  -- state-based action: a sector lasts "until no player controls" a space
  -- sculptor. Before the SBA pass, so CR 704.5u assigns afresh on THIS pass when
  -- a sculptor is still on the battlefield, and inside the recursion guard for
  -- Soulbond's reason.
  unsectored <- SpaceSculptor.settle
  checking <- State.get
  let standing = not unpaired && not unsectored && projectsLike projected checking
  (acted, judged) <- Sba.performStateBasedActionsGiven (if standing then Just board2 else Nothing) (Resolve.runDamageRewriteEffect playSubgame)
  -- CR 614.1a: a loss the pass replaced (Lich's Mirror) ran its effects inside
  -- the pass (its `instead`); anything else queued runs HERE, before the
  -- triggers are placed.
  unqueued <- State.gets (Seq.null . StoredEffects.pendingReplacementEffects . GameState.stored)
  Resolve.runReplacementEffects playSubgame
  scanning <- State.get
  -- A check that acted wrote the board; one that did not wrote nothing a
  -- Snapshot reads but what `readsLike` compares, and an empty queue runs
  -- nothing.
  let readable = not acted && unqueued && readsLike (snd judged) scanning
  -- CR 704.3: triggers wait for a check that performs no state-based action, so
  -- a pass that acted repeats the check first. Proved by the scenario "CR 704.3
  -- triggers from two state-based action passes go on the stack together".
  placed <- if acted then pure False else placePendingTriggersGiven (if readable then Just (fst judged) else Nothing)
  fighting <- State.gets (TurnRegisters.combat . GameState.turn)
  -- Last, and for the same reason the conditional sweep runs first: all three read
  -- state this settle can still change -- CONTROL for all three, and CARD TYPES
  -- for the CR 506.4 scan. Outside the recursion guard on purpose: none makes
  -- further work, and all must run even on a pass where nothing fired, which is
  -- the only pass the settle stops on. Ring.endOnControlChange clearing a
  -- designation after the SBA pass is not a missed check either: both readers of
  -- the mark ask CR 701.54e's "under your control" alongside it, so an unlifted
  -- mark answers False regardless. Order among the three does not matter -- CR
  -- 506.4 asks about combat, CR 302.6 about summoning sickness and CR 701.54a
  -- about the designation, and none reads what another writes.
  State.modify' Combat.removeChanged
  fought <- State.gets (TurnRegisters.combat . GameState.turn)
  resickened <- Summoning.checkControlContinuity
  unmarked <- Ring.endOnControlChange
  -- CR 104.4b inside the recursion too: a pass that keeps acting with nobody
  -- asked anything is a loop of its own -- a borrowed Lich's Mirror replacing
  -- the same loss every pass, which its ruling calls a draw. A game that has
  -- ended settles no further.
  Departure.checkAfterPass
  ended <- State.gets (Maybe.isJust . GameState.result)
  settled <- State.get
  -- A placed trigger, a combatant removed, a sickness or a Ring-bearer mark
  -- dropped writes what a Snapshot reads (TurnRegisters.combat, Object.sickness,
  -- Object.ringBearerFor). Placing none writes TurnRegisters.scannedThrough and
  -- three Snapshots maps, which no module in its import closure reads, and the
  -- CR 603.7 store, which `readsLike` compares.
  let handed = if readable && not placed && fighting == fought && not resickened && not unmarked && readsLike (snd judged) settled then Just judged else Nothing
  if not ended && (swept || returned || phasedIn || orphaned || dayNight || designated || sampledControl || unpaired || unsectored || acted || placed)
    then (\(more, handedOn) -> (acted || placed || more, handedOn)) <$> settlePasses
    else pure (acted || placed, handed)

-- Whether Projection.projectBoard reads `now` as it does `taken`, only
-- settlePasses' samples lying between them. Of what those write, no module in
-- Parun.Engine.Projection's import closure reads:
--
-- - Object.worldSince (Sba.sampleWorldSince), nor, in projecting, the
--   Bookkeeping.nextTimestamp it is stamped from
-- - Snapshots.boardAtControlSample (Event.sampleControl)
-- - Object.exileLookers (Exile.accrueLookers)
-- - Object.exposed and Snapshots.handSights (Event.settleShown)
--
-- What a projection can read is compared:
--
-- - Bookkeeping.turnOrderReversedByStatic (PlayerEffect.sampleTurnOrder)
-- - Snapshots.controlBarred and Snapshots.controlSample (Event.sampleControl).
--   An equal sample also means no Object.controlClock was opened and no
--   GameEvent.ControlChanged logged, each taking a permanent whose sampled
--   controller is new.
-- - GameState.revealedTops (Event.settleShown), where a library card reminted
--   under a new id always leaves a difference: it was recorded there, and is no
--   longer the top card revealed.
projectsLike :: GameState.GameState -> GameState.GameState -> Bool
projectsLike taken now =
  let alike :: (Eq a) => (GameState.GameState -> a) -> Bool
      alike field = field taken == field now
   in alike (Bookkeeping.turnOrderReversedByStatic . GameState.bookkeeping)
        && alike (Snapshots.controlBarred . GameState.snapshots)
        && alike (Snapshots.controlSample . GameState.snapshots)
        && alike GameState.revealedTops

-- Whether a Snapshot taken of `taken` reads `now` alike, a state-based action
-- check that performed nothing (Sba.checkOnce) lying between them, and steps
-- reporting no write. Such a check writes TurnRegisters.damageScannedThrough,
-- GameState.drewFromEmpty, Bookkeeping's event group and last choice, and
-- GameState.scratch, taken inside its Scratch.causing and Scratch.arrivals
-- scopes; no module in a Snapshot's import closure reads any of those but the
-- rest of the scratch. The CR 603.7 store is compared whole: Quantity.Boons
-- reads it.
readsLike :: GameState.GameState -> GameState.GameState -> Bool
readsLike taken now =
  let unscoped gs = (GameState.scratch gs) {Scratch.causing = Nothing, Scratch.arrivals = Nothing}
   in unscoped taken == unscoped now
        && StoredEffects.delayedTriggers (GameState.stored taken) == StoredEffects.delayedTriggers (GameState.stored now)
        && Game.stillPlaying taken == Game.stillPlaying now

-- CR 117.5: settle, then grant `holder` priority with `standing` as the pass
-- count (CR 117.4); nobody holds it during the settle (CR 117.3a, 117.3c).
-- Answers settleHanding's snapshot.
grantAfterSettle :: Set.Set PlayerId.PlayerId -> PlayerId.PlayerId -> Game.Type.Game (Maybe (Snapshot.Snapshot, GameState.GameState))
grantAfterSettle standing holder = do
  State.modify'
    ( \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.priority = Nothing,
                  TurnRegisters.passed = standing
                }
          }
    )
  handed <- settleHanding
  State.modify'
    ( \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.priority = Just holder
                }
          }
    )
  pure handed

-- CR 117.3c: grant `p` priority again after an action they took at priority
-- on `before`. The pass count restarts (CR 117.4), unless CR 734.1 reversed
-- the action whole -- noted in Bookkeeping.undone, no mana ability it
-- activated kept -- which leaves the passes before it standing (CR 734.2).
-- See docs/decisions/whether-a-reversed-action-restarts-the-pass-count.md.
grantAfterAction :: GameState.GameState -> PlayerId.PlayerId -> Game.Type.Game (Maybe (Snapshot.Snapshot, GameState.GameState))
grantAfterAction before p = do
  after <- State.get
  grantAfterSettle (if Shortcut.reversedWhole before after p then TurnRegisters.passed (GameState.turn before) else Set.empty) p

-- Ask the priority holder for an action until every still-playing player has
-- passed in succession (CR 117.4). A full round of passes resolves the top of the
-- stack and hands priority back to the active player; only an EMPTY stack ends
-- the step.
priorityLoop :: Game.Type.Game ()
priorityLoop = do
  handed <- openPriorityWindow
  trail <- carriedTrail
  priorityDecisions trail handed

-- A new window's trail: fresh but for the decisions before it a shortcut can
-- repeat (CR 733.2a), which `crossing` kept on the turn.
carriedTrail :: Game.Type.Game LoopTrail.LoopTrail
carriedTrail = do
  played <- State.gets (LoopTrail.played . TurnRegisters.loopTrail . GameState.turn)
  setTrail LoopTrail.empty
  pure LoopTrail.empty {LoopTrail.played = played}

setTrail :: LoopTrail.LoopTrail -> Game.Type.Game ()
setTrail trail = do
  worked <- State.gets Turn.workedMarker
  State.modify' (setTrailOf worked trail)

-- The trail of this Grand Melee marker's running turn, worked or parked, none
-- if it has none; outside the variant, whose turns have no marker, the turn's.
trailOf :: Maybe Natural.Type.Natural -> GameState.GameState -> LoopTrail.LoopTrail
trailOf marker gs
  | marker == Turn.workedMarker gs = TurnRegisters.loopTrail (GameState.turn gs)
  | otherwise = maybe LoopTrail.empty TurnRegisters.loopTrail (marker >>= \n -> Map.lookup n (GameState.parkedTurns gs))

setTrailOf :: Maybe Natural.Type.Natural -> LoopTrail.LoopTrail -> GameState.GameState -> GameState.GameState
setTrailOf marker trail gs
  | marker == Turn.workedMarker gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.loopTrail = trail}}
  | otherwise = gs {GameState.parkedTurns = maybe id (Map.adjust (\r -> r {TurnRegisters.loopTrail = trail})) marker (GameState.parkedTurns gs)}

-- Part of the way from one priority window to the next, what it asks noted
-- with the decision that closed the last (Shortcut.crossed), so that a
-- shortcut repeats both (CR 733.2a).
crossing :: Game.Type.Game a -> Game.Type.Game a
crossing going = do
  before <- State.get
  (a, heard) <- Shortcut.hearing going
  after <- State.get
  -- CR 807.4c: another marker's turn may have begun meanwhile, and be worked.
  let marker = Turn.workedMarker before
      trail = trailOf marker after
      played = LoopTrail.played trail
  Monad.unless (Seq.null played) $
    let next = Shortcut.crossed before after heard played in seq next (State.modify' (setTrailOf marker trail {LoopTrail.played = next}))
  pure a

-- Priority decisions until the window closes, from a fresh trail.
priorityRounds :: Game.Type.Game ()
priorityRounds = priorityDecisions LoopTrail.empty Nothing

-- Priority decisions from `trail` until the window closes, the first reading
-- `handed` and each handing the next the snapshot it may share
-- (priorityDecision).
priorityDecisions :: LoopTrail.LoopTrail -> Maybe (Snapshot.Snapshot, GameState.GameState) -> Game.Type.Game ()
priorityDecisions trail0 handed0 =
  let loop handed trail = do
        (window, handed') <- priorityDecision handed trail
        case window of
          PriorityWindow.Open trail' -> loop handed' trail'
          PriorityWindow.Closed -> pure ()
   in loop handed0 trail0

-- | The rest of the game from a priority decision: the holder asked again, the
-- step ended, and play on to a result. A search bot restarts a sampled world
-- here (Parun.Play.Search). Only a decision of a step's own priority round
-- (runStepThatBegan) resumes right: not one inside a subgame or a turn
-- marker's unit. A fresh trail forgets CR 733's fragmented-loop record.
resumePriority :: Game.Type.Game Result.Result
resumePriority = do
  priorityRounds
  endCurrentStep
  playGame

-- CR 117.3a: a priority round opens with the active player's grant, unless they
-- have left the game (CR 800.4j).
openPriorityWindow :: Game.Type.Game (Maybe (Snapshot.Snapshot, GameState.GameState))
openPriorityWindow = crossing $ do
  holder <- State.gets priorityHolder
  grantAfterSettle Set.empty holder

-- One priority decision: ask the holder for an action and carry it out, the
-- window staying open with the trail it leaves or closing (CR 117.4).
--
-- settleForPriority (CR 117.5) runs where the board can CHANGE -- once as the
-- window opens, and after each resolution or board-changing action -- never
-- after a bare priority pass, which leaves the game state untouched. Observably
-- identical to settling on every priority grant.
--
-- A bare pass that leaves the window open hands on the menu's snapshot with
-- the state it was taken of, and any other answer the snapshot its settle
-- handed on (settleHanding); the next grant's menu reads it in place of a
-- fresh one where `sharesSnapshot` holds.
--
-- Offers a shortcut repeating a pass just played (CR 733.2a), last, where the
-- holder has one, then one passing to a later place, and notes what the
-- decision was for a later one (Parun.Engine.Shortcut).
priorityDecision :: Shortcut.Deciding
priorityDecision handed trail = do
  now <- State.gets (\gs -> Shortcut.MkMoment {Shortcut.game = gs, Shortcut.trail = trail, Shortcut.handed = handed})
  recordedDecision (Just now) handed trail

-- A decision with its trail noting it, offering a shortcut from `now`, or none
-- where a shortcut is itself repeating it: an action no longer on the menu is
-- looked for to its end, which would start repeats within the repeat.
recordedDecision :: Maybe Shortcut.Moment -> Shortcut.Deciding
recordedDecision now handed trail = do
  before <- State.get
  ((window, handed'), heard) <- Shortcut.hearing (unrecordedDecision now handed trail)
  after <- State.get
  case window of
    PriorityWindow.Closed
      | playsOn after ->
          let played = Shortcut.playedAfter before after trail heard in seq played (setTrail LoopTrail.empty {LoopTrail.played = played})
    _ -> pure ()
  pure (Shortcut.record before after trail heard window, handed')

-- Whether a game is neither over nor just restarted (CR 728.4).
playsOn :: GameState.GameState -> Bool
playsOn gs = Maybe.isNothing (GameState.result gs) && GameState.restartSignal gs == RestartSignal.Playing

-- A decision offering no shortcut, played on past the window it closes to the
-- next one, as playing by hand goes on to it: closed still where the game ends
-- or restarts first.
--
-- In a Grand Melee (CR 807.4b) it plays on in the turns of the marker it began
-- on alone, closed where that marker's next turn can't begin yet (CR 807.4d;
-- docs/decisions/what-the-other-running-turns-do-during-a-shortcut.md).
passingDecision :: Shortcut.Deciding
passingDecision handed trail = do
  marker <- State.gets Turn.workedMarker
  decided@(window, _) <- recordedDecision Nothing handed trail
  gs <- State.get
  case window of
    PriorityWindow.Closed
      | playsOn gs -> do
          endCurrentStep
          next <- nextWindow marker
          case next of
            Nothing -> pure (window, Nothing)
            Just handing -> do
              carried <- carriedTrail
              pure (PriorityWindow.Open carried, handing)
    _ -> pure decided

-- Play on, as playGame does, until a step opens its priority window, for what
-- its first decision is handed: Nothing if the game ends first, or if this
-- Grand Melee marker, whose turns alone are played, has none running.
nextWindow :: Maybe Natural.Type.Natural -> Game.Type.Game (Maybe Shortcut.Handed)
nextWindow marker = do
  Departure.checkMandatoryLoop
  Foldable.for_ marker $ \n ->
    State.modify' (\gs -> if Map.member n (GameState.parkedTurns gs) then workOn n gs else gs)
  ended <- State.gets (\gs -> Maybe.isJust (GameState.result gs) || Turn.workedMarker gs /= marker)
  if ended
    then pure Nothing
    else
      enterStep >>= \began -> case began of
        Nothing -> nextWindow marker
        Just phase ->
          startStep phase >>= \started -> case started of
            Nothing -> pure Nothing
            Just True -> Just <$> openPriorityWindow
            Just False -> endCurrentStep >> nextWindow marker

unrecordedDecision :: Maybe Shortcut.Moment -> Shortcut.Deciding
unrecordedDecision now handed trail = do
  -- CR 104.4b, checked HERE as well as at playGame's loop head: a
  -- resolution cycle repeats inside one priority round and never reaches it.
  Departure.checkMandatoryLoop
  finished <- State.gets (Maybe.isJust . GameState.result)
  restarted <- State.gets GameState.restartSignal
  case restarted of
    -- CR 728.4: a restart resolved under this loop, so the game it was
    -- running has ended (CR 728.1) and been rebuilt. Stop without granting
    -- priority and without touching TurnRegisters.priority, which the rebuild
    -- already set to Nothing.
    RestartSignal.Restarted -> pure (PriorityWindow.Closed, Nothing)
    RestartSignal.Playing ->
      if finished
        then
          (PriorityWindow.Closed, Nothing)
            <$ State.modify'
              ( \gs ->
                  gs
                    { GameState.turn =
                        (GameState.turn gs)
                          { TurnRegisters.priority = Nothing
                          }
                    }
              )
        else do
          gs <- State.get
          case TurnRegisters.priority (GameState.turn gs) of
            Nothing -> pure (PriorityWindow.Closed, Nothing)
            Just p ->
              if Foldable.elem p (Game.stillPlaying gs)
                then do
                  -- CR 104.3a: asked before anything else, and keyed to `p` --
                  -- the TRUE player, never `Decide.deciderFor p`.
                  -- Prompt.Concede carries no Decider precisely so this
                  -- cannot be got wrong (CR 724.6).
                  concession <- Game.ask (Prompt.Concede p)
                  othersLeft <- case concession of
                    Concession.Continues -> offerConcessions p
                    Concession.Concedes -> pure False
                  case concession of
                    Concession.Concedes -> do
                      -- CR 104.3a: leaves the game IMMEDIATELY. Not a
                      -- state-based action (CR 104.3b), so it does not wait
                      -- for a settle and nothing goes on the stack.
                      Departure.leaveGame Departure.Type.Conceded p
                      -- CR 800.4a: priority passes to the next still-playing
                      -- player; nextStillPlaying looks `p` up in the full
                      -- seating order, so it finds the successor even though
                      -- leaveGame has already run. The pass count restarts (CR
                      -- 117.4); the CR does not settle that directly, but not
                      -- resetting risks resolving a spell a player would have
                      -- responded to. See
                      -- docs/decisions/whether-a-concession-restarts-the-pass-count.md.
                      -- CR 117.5: the departure changed the board, so the next
                      -- player's priority waits on a settle.
                      next <-
                        State.gets
                          ( \g ->
                              passPriorityFrom
                                g
                                  { GameState.turn =
                                      (GameState.turn g)
                                        { TurnRegisters.passed = Set.empty
                                        }
                                  }
                                p
                          )
                      (,) (PriorityWindow.Open trail) <$> grantAfterSettle Set.empty next
                    -- CR 104.3a: another player left; `p` keeps priority,
                    -- asked again on the board the departure left (CR
                    -- 117.5), the pass count restarting as above.
                    Concession.Continues | othersLeft -> do
                      (,) (PriorityWindow.Open trail) <$> grantAfterSettle Set.empty p
                    Concession.Continues -> do
                      -- CR 400.11: the cards outside the game a permission
                      -- lets `p` play stand in as objects while they choose.
                      State.modify' (Event.offerOutside p)
                      -- CR 108.1: what the menu's play-as-copy offers read.
                      Cast.learnPlayAsCopyCards p
                      offering <- State.get
                      let decider = Decide.deciderFor p gs
                          snapshot = case handed of
                            Just (shared, taken) | sharesSnapshot taken offering -> shared
                            _ -> Snapshot.whole offering
                          -- A host limit narrows the menu before anything
                          -- reads it (Limit.offered).
                          (actions, offersAChoice) = Limit.offered offering (Action.legalMenuGiven snapshot p offering)
                          -- CR 104.4b: a menu that is only Pass offers no
                          -- optional action, so it does not break a loop of
                          -- mandatory actions -- still ASKED, just not
                          -- RECORDED as a choice. Asked of legalMenu's probe,
                          -- not the menu's length: the menu is lazy, and
                          -- forcing its spine at every grant cost a 70%
                          -- slowdown on Parun.ReplaySpec.
                          -- CR 733.3: a fragmented loop narrows the named
                          -- player's menu, and refuses the completions
                          -- an activation on it may not repeat, asked only
                          -- where the raw menu offered a choice, so a
                          -- Pass-only grant pays nothing for it. Narrowed
                          -- to Pass alone, the menu goes the way any
                          -- Pass-only menu does.
                          here = Fragmented.digest gs
                          settled = if offersAChoice then Fragmented.settle here trail else trail
                          (looping, refusedCompletions) = if offersAChoice then Fragmented.forbidden here gs p settled else (Set.empty, Set.empty)
                          unrefused refusals action = Set.notMember (Fragmented.choiceKey here action) refusals
                          -- CR 733.2c: a player who shortened a shortcut to
                          -- here may not do what it proposed, while there is
                          -- anything else to choose.
                          barred = case LoopTrail.stopping trail of
                            Just (pid, proposed) | offersAChoice, pid == p, Foldable.any (\action -> action /= proposed && unrefused looping action) actions -> Just proposed
                            _ -> Nothing
                          mustAct = barred == Just Action.Type.Pass
                          refused = Foldable.foldr (Set.insert . Fragmented.choiceKey here) looping barred
                          menu = if Set.null refused then actions else filter (unrefused refused) actions
                          -- Unnarrowed, the menu is the probe's.
                          narrowedChoice
                            | Set.null refused = offersAChoice
                            | mustAct = True
                            | otherwise = case menu of
                                _ : _ : _ -> True
                                _ -> False
                          -- CR 733.2a: judged after CR 104.4b's question, and
                          -- last, so a menu read only as far as its answer
                          -- tries no repeat.
                          repeatable = case now of
                            Just moment | offersAChoice && narrowedChoice -> Shortcut.passes passingDecision p menu moment
                            _ -> []
                          -- CR 733.2a: offered on a menu of Pass alone too,
                          -- being no choice for CR 104.4b.
                          passable = Foldable.any (Shortcut.passable p) now
                          shown = menu <> (Action.Type.RepeatPass <$ take 1 repeatable) <> (Action.Type.PassAhead <$ Monad.guard passable)
                      answered <-
                        if offersAChoice && narrowedChoice
                          then Game.choose (Prompt.ChooseAction decider p shown)
                          else Game.ask (Prompt.ChooseAction decider p shown)
                      -- CR 734.1: why the player's last action was
                      -- reversed is news only until they choose the next.
                      Game.clearUndoing p
                      -- FILTERED, NOT TRUSTED: everything Action.legalActions
                      -- computed -- CR 302.6's tap-sickness gate, CR 307.5
                      -- timing, cost payability, CR 305.2's land allowance,
                      -- CR 117.1a's casting timing and every prohibition --
                      -- is enforced here, acting on an unoffered answer
                      -- making all of it advisory. Rejecting to Pass keeps
                      -- the loop total and cannot wedge the game; to the
                      -- menu's first entry where Pass is refused (CR 733.2c).
                      let chosen
                            | Foldable.elem answered menu = answered
                            | answered == Action.Type.RepeatPass && not (Foldable.null repeatable) = answered
                            | answered == Action.Type.PassAhead && passable = answered
                            | mustAct = Maybe.fromMaybe Action.Type.Pass (Maybe.listToMaybe menu)
                            | otherwise = Action.Type.Pass
                          refusing completion = not (Set.null refusedCompletions) && Set.member (Fragmented.choiceKey here chosen, Fragmented.completionKey here completion) refusedCompletions
                          trail' = if offersAChoice then Fragmented.record here p chosen settled else trail
                      State.modify' (Event.keepOutsideFind (Action.playedObject chosen))
                      -- CR 117.4 / 805.5b: every team has passed in
                      -- succession once every still-playing player has, a
                      -- team passing only when all its players do.
                      let passed = Set.insert p (TurnRegisters.passed (GameState.turn gs))
                          everyone = Foldable.all (\x -> Set.member x passed) (filter (GrandMelee.eligible gs) (Game.stillPlaying gs))
                      case chosen of
                        -- CR 733.2: `repeatable` holds a pass wherever this
                        -- was chosen, and only from a `now`.
                        Action.Type.RepeatPass -> case (now, NonEmpty.nonEmpty repeatable) of
                          (Just moment, Just offered) -> Shortcut.propose p offered moment
                          _ -> pure (PriorityWindow.Open trail, Nothing)
                        Action.Type.PassAhead -> case now of
                          Just moment -> Shortcut.proposePassing passingDecision p moment
                          Nothing -> pure (PriorityWindow.Open trail, Nothing)
                        Action.Type.Pass -> do
                          -- modify' over `State.put gs {...}`: `gs` predates
                          -- the prompt, and putting it back would discard
                          -- Bookkeeping.sinceQuestion (CR 104.4b), making every
                          -- loop look mandatory.
                          if everyone
                            then case TurnRegisters.stack (GameState.turn gs) of
                              [] ->
                                (PriorityWindow.Closed, Nothing)
                                  <$ State.modify'
                                    ( \g ->
                                        g
                                          { GameState.turn =
                                              (GameState.turn g)
                                                { TurnRegisters.priority = Nothing,
                                                  TurnRegisters.passed = passed
                                                }
                                          }
                                    )
                              _ -> do
                                -- CR 117.3b: nobody holds priority from
                                -- the last pass until after resolution.
                                State.modify'
                                  ( \g ->
                                      g
                                        { GameState.turn =
                                            (GameState.turn g)
                                              { TurnRegisters.priority = Nothing
                                              }
                                        }
                                  )
                                Stack.resolveTopWith playSubgame
                                ended <- State.gets (TurnRegisters.endTurnSignal . GameState.turn)
                                case ended of
                                  -- CR 725.1f / CR 725.2f: an effect ended
                                  -- the turn, or the combat phase, as that
                                  -- object resolved, so no player gets
                                  -- priority for the rest of this process.
                                  -- Returning BEFORE settleForPriority is
                                  -- the point: both rules put the abilities
                                  -- that triggered during the process onto
                                  -- the stack at the step CR 725.1d or CR
                                  -- 725.2d jumped to, and settling here
                                  -- would place them now. That rule has
                                  -- already ended this step, so
                                  -- endStep sweeps it
                                  -- exactly as it would a step that ended by
                                  -- itself.
                                  EndTurnSignal.Ended ->
                                    (PriorityWindow.Closed, Nothing)
                                      <$ State.modify'
                                        ( \g ->
                                            g
                                              { GameState.turn =
                                                  (GameState.turn g)
                                                    { TurnRegisters.priority = Nothing
                                                    }
                                              }
                                        )
                                  EndTurnSignal.Running -> do
                                    handedOn <- settleHanding
                                    State.modify'
                                      ( \g ->
                                          g
                                            { GameState.turn =
                                                (GameState.turn g)
                                                  { TurnRegisters.passed = Set.empty,
                                                    TurnRegisters.priority = Just (priorityHolder g)
                                                  }
                                            }
                                      )
                                    pure (PriorityWindow.Open trail', handedOn)
                            else do
                              State.modify'
                                ( \g ->
                                    g
                                      { GameState.turn =
                                          (GameState.turn g)
                                            { TurnRegisters.passed = passed,
                                              TurnRegisters.priority =
                                                Just
                                                  ( passPriorityFrom
                                                      gs
                                                        { GameState.turn =
                                                            (GameState.turn gs)
                                                              { TurnRegisters.passed = passed
                                                              }
                                                        }
                                                      p
                                                  )
                                            }
                                      }
                                )
                              -- A bare pass that leaves the window open hands
                              -- the menu's snapshot on.
                              pure (PriorityWindow.Open trail', Just (snapshot, offering))
                        Action.Type.Play oid mName -> do
                          -- CR 116.2a: the special action, made under a
                          -- CR 601.3 permission (Cast.playLand).
                          Event.takingSpecialAction $ Cast.playLand (Resolve.settleWith playSubgame) False p oid mName
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        Action.Type.Cast oid name facing -> do
                          -- CR 611.2a's spend is Cast.castSpellWith's own,
                          -- so the two other doors into a cast -- a search's
                          -- CR 601.3 offer and Parun.Engine.Resolve's -- spend
                          -- the same grant this one does.
                          --
                          -- CR 733.3: completed as the state it leaves, the
                          -- spell's announcement and payment on it
                          -- (Fragmented.paid), and reversed as an illegal
                          -- action (CR 734.1) where a fragmented loop has
                          -- already completed it so here -- the
                          -- ActivateManaAbility arm's shape, and its
                          -- exclusion of a cast that touched a library.
                          -- data/scenarios/fragmented's Blinking Spirit
                          -- scenarios prove the refusal.
                          pre <- State.get
                          Game.byStackObject (Cast.castSpell performManaAbility p oid name facing)
                          post <- State.get
                          let completion = Completion.MkCompletion {Completion.announcement = Nothing, Completion.paid = Fragmented.paid Nothing post}
                              completed = if Cost.touchedLibrary pre post then Nothing else Just completion
                          Monad.when (Foldable.any refusing completed) (Cost.restoreKeepingLibraryActions pre >> Game.noteUndoing p Undoing.RepeatedLoop)
                          -- CR 707.10 / 601.2i: a copy a StoredEffects.copyCasts
                          -- row allowed has become cast where the cast spent the
                          -- row (Event.castFromOutside), and the row's recopy
                          -- runs as it does.
                          cast <- State.get
                          let row = Game.copyCastOf oid pre
                              spentRow r = Foldable.notElem r (StoredEffects.copyCasts (GameState.stored cast))
                          Foldable.for_ (List.filter spentRow (Maybe.maybeToList row)) (Resolve.recopyAbility playSubgame)
                          (,) (PriorityWindow.Open (Fragmented.complete completed trail')) <$> grantAfterAction gs p
                        -- CR 116.2b / 702.37e / 701.40b: a special action, so
                        -- nothing goes on the stack and no player gets a
                        -- window to respond. Priority is retained and the
                        -- pass count restarts, CR 117.4's "passing in
                        -- succession" meaning without actions in between.
                        -- Every special action runs in CR 401.5's window
                        -- (Event.takingSpecialAction).
                        Action.Type.TurnFaceUp oid procedure -> do
                          Event.takingSpecialAction $ FaceDown.turnFaceUp performManaAbility p procedure oid
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2m / 709.5e: a special action too, the
                        -- TurnFaceUp arm's shape. What CR 709.5h's trigger
                        -- sees is the DESIGNATION, which settleForPriority
                        -- gathers like any other.
                        Action.Type.Unlock oid half -> do
                          Event.takingSpecialAction $ Room.unlock performManaAbility p oid half
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2e: a special action too, the TurnFaceUp
                        -- arm's shape. The discard goes through the CR
                        -- 701.9a funnel rather than a zone move, so an
                        -- ability that triggers on a discard sees it --
                        -- Ordinary and not ToPayCyclingCost, CR 702.29c's
                        -- cause being a cycling ability's cost.
                        Action.Type.DiscardFromHand oid -> do
                          Event.takingSpecialAction $ Event.discard (Resolve.settleWith playSubgame) DiscardCause.Ordinary p oid
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2k / 702.170b: a special action too, the
                        -- TurnFaceUp arm's shape.
                        Action.Type.Plot oid cost -> do
                          Event.takingSpecialAction $ Plot.plot performManaAbility p oid cost
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2h / 702.143b: a special action too.
                        Action.Type.Foretell oid -> do
                          Event.takingSpecialAction $ Foretell.foretell performManaAbility p oid
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2f / 702.62a: a special action too, and
                        -- the one whose window is the card's own
                        -- castability rather than a phase.
                        Action.Type.Suspend oid -> do
                          Event.takingSpecialAction $ Suspend.suspend performManaAbility p oid
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2g / 702.139a: a special action too, and
                        -- the one that takes no object -- Player.companion
                        -- names the card, outside the game having no
                        -- object to name it with (CR 400.11).
                        Action.Type.PutCompanionIntoHand -> do
                          Event.takingSpecialAction $ Companion.take performManaAbility p
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2i / 901.9: a special action too, and one
                        -- that takes no object; CR 901.9a-c give the roller
                        -- priority afterwards whatever the die shows.
                        Action.Type.RollPlanarDie -> do
                          Event.takingSpecialAction $ Planechase.roll performManaAbility p
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- Pippa, Duchess of Dice's ruling: no stack, and
                        -- the player keeps priority (Parun.Engine.Action's
                        -- shownDieRerolls).
                        Action.Type.RerollShownDie stated die -> do
                          Resolve.rerollShownDieWith playSubgame p stated die
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2j / 702.106c: a special action too.
                        Action.Type.TurnConspiracyFaceUp oid -> do
                          Event.takingSpecialAction $ Conspiracy.turnFaceUp p oid
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2c: a special action too, and the one whose
                        -- permission came from a resolution rather than
                        -- from printed text. CR 613.1's next projection is
                        -- what makes the ending visible; nothing is undone.
                        Action.Type.EndEffect _ resolution -> do
                          Event.takingSpecialAction $ EndEffect.endEffect performManaAbility p resolution
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2c: a special action too, whose payment
                        -- leaves the offer in place.
                        Action.Type.MakeLaterPayment _ createdAt -> do
                          Event.takingSpecialAction $ do
                            paid <- LaterPayment.pay performManaAbility p createdAt
                            Foldable.for_ paid (Resolve.runLaterPayment playSubgame)
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 307.5: Talon Gates' special action, its
                        -- effects run without the stack.
                        Action.Type.PerformAsASorcery oid -> do
                          Event.takingSpecialAction $ Resolve.runSorcerySpeedAction playSubgame p oid
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2c / 116.3: Channel's life for mana.
                        Action.Type.PayLifeForMana life mana -> do
                          _ <- Event.takingSpecialAction (Cost.payLifeForMana performManaAbility p life mana)
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 116.2d: a special action too.
                        Action.Type.Ignore oid name -> do
                          Event.takingSpecialAction $ Ignore.ignore performManaAbility p oid name
                          (,) (PriorityWindow.Open trail') <$> grantAfterAction gs p
                        -- CR 605.3a's first window, and CR 605.3b's
                        -- immediacy: the ability does not go on the stack,
                        -- so activating it is over by the time this returns.
                        -- Cost.tapForMana is the same activation CR 605.3a's
                        -- other two windows take, so this arm decides only
                        -- WHEN it may happen, and notes one whose cost went
                        -- unpaid as reversed (CR 734.1).
                        --
                        -- CR 733.3: completed as the state it leaves
                        -- (Fragmented.paid), and reversed as an illegal
                        -- action (CR 734.1) where a fragmented loop has
                        -- already completed it so here. One that touched a
                        -- library is never refused, since CR 734.1's last
                        -- sentence forbids reversing it. One that activated
                        -- another mana ability to pay its cost is never
                        -- refused either, a deliberate under-detection: the
                        -- loop is caught a step later. Both exclusions are
                        -- a REGRESSION FENCE: no test loops such a mana
                        -- ability. data/scenarios/fragmented's Freed from
                        -- the Real scenarios prove the refusal.
                        --
                        -- Compared by the state it leaves, so a tap for
                        -- another colour is not refused, though CR 605.3b
                        -- and 608.2d make the colour a resolution choice,
                        -- which `Fragmented.forbidden` otherwise ignores.
                        -- Another deliberate under-detection: parun asks for
                        -- the colour at activation (Prompt.ChooseManaYield).
                        Action.Type.ActivateManaAbility oid -> do
                          pre <- State.get
                          (activated, (nested, _), _, _) <- Cost.tapForManaWith performManaAbility id (const False) Set.empty Set.empty p oid
                          Monad.unless activated (Game.noteUndoing p Undoing.UnpaidCost)
                          post <- State.get
                          let completion = Completion.MkCompletion {Completion.announcement = Nothing, Completion.paid = Fragmented.paid Nothing post}
                              completed = if Foldable.null nested && not (Cost.touchedLibrary pre post) then Just completion else Nothing
                          Monad.when (Foldable.any refusing completed) (Cost.restoreKeepingLibraryActions pre >> Game.noteUndoing p Undoing.RepeatedLoop)
                          (,) (PriorityWindow.Open (Fragmented.complete completed trail')) <$> grantAfterAction gs p
                        Action.Type.Activate oid ability -> do
                          completed <- Game.byStackObject (Activate.activateAbilityWith refusing playSubgame p oid ability)
                          (,) (PriorityWindow.Open (Fragmented.complete completed trail')) <$> grantAfterAction gs p
                else do
                  -- CR 800.4a (last sentence): `p` departed in the settle
                  -- before its grant -- e.g. paying a life cost inside
                  -- settleForPriority (CR 119.4) -- before being asked
                  -- anything. Departure.depart does not touch
                  -- TurnRegisters.priority, so the granted `Just p` would
                  -- otherwise survive to the Concede prompt.
                  State.modify'
                    ( \g ->
                        g
                          { GameState.turn =
                              (GameState.turn g)
                                { TurnRegisters.priority = Just (passPriorityFrom g p)
                                }
                          }
                    )
                  pure (PriorityWindow.Open trail, Nothing)

-- Whether the menu at `offering` can read the snapshot the previous grant's
-- menu took of `taken`, a bare pass (priorityDecision) lying between them, or
-- the one a settle handed on (settleHanding). That pass, or the grant after
-- the settle, writes TurnRegisters.priority and TurnRegisters.passed, and the
-- prompts around it CR 104.4b's tallies and Bookkeeping.undone; no module a
-- Snapshot reads imports a reader of those, Game only writing the last
-- ones. Every other write between the two menus is ruled out here: a stand-in
-- (Event.offerOutside, Event.keepOutsideFind), a player leaving the game (CR
-- 104.4b's Departure.checkMandatoryLoop), and a reference card learned
-- (Cast.learnPlayAsCopyCards, which only inserts).
sharesSnapshot :: GameState.GameState -> GameState.GameState -> Bool
sharesSnapshot taken offering =
  Foldable.null (Event.standIns taken)
    && Foldable.null (Event.standIns offering)
    && Game.stillPlaying taken == Game.stillPlaying offering
    && Map.size (Bookkeeping.referenceCards (GameState.bookkeeping taken)) == Map.size (Bookkeeping.referenceCards (GameState.bookkeeping offering))

-- CR 104.3a: every still-playing player but the priority holder `p`, asked in
-- turn order whether they concede, right after `p` is and before `p`'s action,
-- so a concession made while `p` decides takes effect at once: a host takes
-- it back to the conceder's question (Parun.Play.Command.rewinding). Grand
-- Melee's players without priority (CR 807.5a) are asked here too. Asked of
-- the TRUE player, as the holder is. Whether any left.
offerConcessions :: PlayerId.PlayerId -> Game.Type.Game Bool
offerConcessions p = do
  gs <- State.get
  fmap Foldable.or . Traversable.for (filter (/= p) (Game.stillPlayingInOrder gs)) $ \other -> do
    -- One conceding can take others out with it (CR 810.8b) or end the game.
    now <- State.get
    if Maybe.isJust (GameState.result now) || Foldable.notElem other (Game.stillPlaying now)
      then pure False
      else do
        concession <- Game.ask (Prompt.Concede other)
        case concession of
          Concession.Concedes -> True <$ Departure.leaveGame Departure.Type.Conceded other
          Concession.Continues -> pure False

-- CR 500.7 / 800.4k / 800.4m: this turn is over, so begin the next one -- a
-- pending EXTRA turn if there is one, and otherwise the turn of the next SEAT in
-- the seating order whose player is still in the game (takeNextTurn's question).
-- CR 800.4k: a turn a departed player would begin does not begin, so such a seat
-- is walked past. CR 800.4m: durations lasting until that player's next turn last
-- until that turn WOULD have begun, so Expiry.dropAtTurnOf fires at every
-- departed seat the walk passes and at every extra turn popped (for the seat
-- that does begin one, the same call is CR 611.2a); under CR 805.4 a departed
-- seat whose team plays on waits for its team's turn. CR 702.26n hangs off
-- that same moment, so Phasing.orphanSchedule fires at both places -- but only
-- where the turn does not begin, a seat that begins one being nobody's orphan.
--
-- CR 500.11 / 614.10: a turn a skip takes is proceeded past as though it didn't
-- exist, which is NOT CR 800.4k's turn that doesn't begin: none of the "would
-- have begun" sweeps run for it, so "until your next turn" runs on past it
-- (Hope of Ghirapur's ruling) and CR 724.1b's pending control waits for a turn
-- actually taken. Event.beginsPhase asks every seat and every extra turn that
-- would begin, through CR 616.1's loop.
handoffTurn :: Game.Type.Game ()
handoffTurn = takeNextTurn

-- CR 500.7 / 103.1: the seat the ordinary turn order resumes from, read through
-- one function so the two callers cannot drift -- the active player, unless an
-- extra turn is under way, when it is the seat that turn was inserted after.
turnAnchorOf :: GameState.GameState -> PlayerId.PlayerId
turnAnchorOf gs = Maybe.fromMaybe (TurnRegisters.activePlayer (GameState.turn gs)) (TurnRegisters.turnAnchor (GameState.turn gs))

-- CR 500.7: extra turns are added directly after the specified turn, and every
-- extra turn joins GameState.extraTurns only during the turn it follows
-- (dueExtraTurns) -- so popping the entry here, before the seating order is
-- consulted, is the whole of "directly after". The rule's last sentence makes
-- the store a stack, so this takes its HEAD. The anchor does NOT move (see
-- TurnRegisters.turnAnchor): CR 500.7 adds a turn and removes none, so the turn
-- that would have followed still follows it -- observable only when the taker
-- is not the active player, where it stops the extra turn eating that player's
-- ordinary one. CR 800.4k applies as to an ordinary turn: it does not begin,
-- the entry is still SPENT, and both "would have begun" rules still fire --
-- under CR 805.4 only once the taker's whole team has left.
--
-- CR 805.8: under the shared team turns option the taker's team takes the extra
-- turn, which beginTurnOf's CR 805.4 answer gives it, an arm here being needed
-- only for a departed taker (takeOrdinaryTurn's teammate). One
-- effect's entries are already one per team (Parun.Engine.Resolve.Effect's
-- TakeExtraTurn arm).
--
-- CR 807.4: a Grand Melee game's markers decide instead (takeMarkedTurn).
--
-- First the outgoing turn, having taken its last step, ends what lasts it and
-- outlived its cleanup step (Expiry.TurnEnded): a turn whose phases are
-- reversed (Topsy Turvy) takes that step second. Before an extra turn's entry
-- is popped, so a duration naming that turn (Expiry.DuringExtraTurn) still
-- sees it pending.
takeNextTurn :: Game.Type.Game ()
takeNextTurn = do
  State.modify' (Expiry.sweep Expiry.TurnEnded)
  markers <- State.gets GameState.turnMarkers
  if Foldable.null markers then takeOrdinaryTurn else takeMarkedTurn

-- takeNextTurn without turn markers.
takeOrdinaryTurn :: Game.Type.Game ()
takeOrdinaryTurn = do
  gs <- State.get
  case GameState.extraTurns gs of
    [] -> walkToNextTurn (Foldable.length (GameState.seating gs)) (turnAnchorOf gs) (turnAnchorOf gs)
    entry : rest -> do
      let pid = ExtraTurn.taker entry
          -- The entry is spent whether it begins, is skipped, or is CR
          -- 800.4k's, and the ordinary rotation resumes from the same seat.
          popped =
            gs
              { GameState.extraTurns = rest,
                GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.turnAnchor = Just (turnAnchorOf gs)
                    }
              }
      State.put popped
      -- CR 805.4 / 805.8: under the shared team turns option the extra turn is
      -- the taker's team's, so a departed taker's teammate still playing begins
      -- it, and CR 800.4k spends it only once the whole team has left.
      let playing = Game.stillPlayingInOrder popped
          takerOf = if Foldable.elem pid playing then Just pid else Foldable.find (Turn.sharesTurn popped pid) playing
      case takerOf of
        Just taker -> do
          -- CR 614.10a: Magosi, the Waterveil's ruling makes a pending extra
          -- turn "your next turn" whatever order the effects resolved in, so
          -- it is asked here before the seating order is.
          begins <- Event.beginsPhase (SkipWindow.WholeTurn TurnKind.ExtraTurn) taker
          if begins
            then -- CR 500.11: this turn's OWN skips (Savor the Moment) come
            -- into being as it begins, and only on this branch -- neither a
            -- skipped entry nor the CR 800.4k entry below belongs to a turn
            -- that begins. Nothing of this turn has started yet, so CR 614.10
            -- is not yet in the way.
              State.modify' (Replacement.installTurnSkips entry . beginTurn (Just (ExtraTurn.createdAt entry)) taker . dropAtTurnOfTeam taker)
            else takeOrdinaryTurn
        Nothing -> do
          -- CR 702.26n, as on walkToNextTurn's departed-seat branch below: this
          -- entry is a turn `pid` would have begun, so a row keyed to them is
          -- rescheduled here too. No board reaches it, an extra turn for a
          -- departed player needing a phased-out permanent besides, so it is
          -- the rule written out at its second site rather than a proved one.
          State.modify' (wouldHaveBegun pid)
          takeOrdinaryTurn

-- CR 807.4c-d / 807.4g / 807.4i-j: the worked marker's turn has ended. It is
-- closed, and the marker kept, passed or removed (GrandMelee.passTurn); then
-- every marker whose holder can begin begins its turn (beginReady). An extra
-- turn whose taker has left is spent.
takeMarkedTurn :: Game.Type.Game ()
takeMarkedTurn = do
  gs <- State.get
  let marker = Turn.workedMarker gs
  let playing = Game.stillPlaying gs
      (gone, staying) = List.partition (\entry -> Foldable.notElem (ExtraTurn.taker entry) playing) (GameState.extraTurns gs)
      spent = Foldable.foldl' (flip wouldHaveBegun) gs {GameState.extraTurns = staying} (fmap ExtraTurn.taker gone)
  State.put (closeTurn (maybe id GrandMelee.passTurn (Turn.workedMarker spent) spent))
  -- CR 807.4g: a removed marker's planes.
  Planechase.markerlessToBottom
  beginReady
  -- CR 733.2a: a shortcut can repeat what the marker's last turn held in its
  -- next.
  State.modify' (setTrailOf marker (TurnRegisters.loopTrail (GameState.turn gs)))

-- CR 807.4b / 807.4d: begin the turn of each marker with none under way whose
-- holder can begin, in number order
-- (docs/decisions/in-what-order-grand-melees-running-turns-are-asked.md), and
-- the first such marker regardless when no turn would otherwise run.
beginReady :: Game.Type.Game ()
beginReady = do
  gs <- State.get
  let running = Foldable.any TurnMarker.underWay (GameState.turnMarkers gs)
  case GrandMelee.nextMarker gs of
    Just marker | not running || not (GrandMelee.blocked marker gs) -> beginMarked marker >> beginReady
    _ -> pure ()

-- CR 807.4i / 807.4j: begin this marker's turn in a fresh set of turn fields
-- -- its holder's pending extra turn first (GrandMelee.begin) -- after the
-- departed seats its marker passed on the way, each a turn that would have
-- begun, as on walkToNextTurn's departed-seat branch (CR 800.4k, 800.4m,
-- 702.26n).
--
-- CR 500.11: a skipped turn passes its marker on as at the end of a turn
-- (docs/decisions/where-a-skipped-grand-melee-turn-leaves-its-marker.md).
beginMarked :: TurnMarker.TurnMarker -> Game.Type.Game ()
beginMarked marker = do
  State.modify' (workOn (TurnMarker.number marker))
  gs <- State.get
  let pid = TurnMarker.holder marker
      (entry, begun) = GrandMelee.begin marker gs
      -- docs/decisions/when-a-departed-grand-melee-players-turn-would-have-begun.md.
      departedSeats = GrandMelee.departedRightOf pid begun
  State.put (Foldable.foldl' (flip wouldHaveBegun) begun departedSeats)
  begins <- Event.beginsPhase (SkipWindow.WholeTurn (maybe TurnKind.AnyTurn (const TurnKind.ExtraTurn) entry)) pid
  if not begins
    then State.modify' (GrandMelee.passTurn (TurnMarker.number marker))
    else State.modify' $ \g ->
      let swept =
            (dropAtTurnOfTeam pid g)
              { GameState.turn =
                  (GameState.turn (dropAtTurnOfTeam pid g))
                    { TurnRegisters.turnAnchor = Nothing
                    }
              }
       in case entry of
            Just extra -> Replacement.installTurnSkips extra (newTurn (Just (ExtraTurn.createdAt extra)) pid swept)
            Nothing -> newTurn Nothing pid swept

-- CR 807.4b: work marker `n`'s turn: park the worked turn, if one runs, and
-- make `n`'s GameState.turn, a turn not yet begun if it has none parked.
workOn :: Natural.Type.Natural -> GameState.GameState -> GameState.GameState
workOn n gs =
  let worked = Turn.workedMarker gs
   in if worked == Just n
        then gs
        else
          let parked = maybe id (\w -> Map.insert w (GameState.turn gs)) worked (GameState.parkedTurns gs)
           in gs
                { GameState.turn = Map.findWithDefault (unbegunRegisters gs) n parked,
                  GameState.parkedTurns = Map.delete n parked
                }

-- The fields of a turn not yet begun, as closeTurn leaves them, for newTurn.
unbegunRegisters :: GameState.GameState -> TurnRegisters.TurnRegisters
unbegunRegisters gs =
  (GameState.turn (closeTurn gs))
    { TurnRegisters.stack = [],
      TurnRegisters.priority = Nothing,
      TurnRegisters.passed = Set.empty,
      TurnRegisters.combat = Combat.emptyCombat,
      TurnRegisters.turnAnchor = Nothing,
      TurnRegisters.endTurnSignal = EndTurnSignal.Running,
      TurnRegisters.turnResume = TurnResume.AtStepStart,
      TurnRegisters.loopTrail = LoopTrail.empty
    }

-- CR 807.4b / 807.5: one unit of one running Grand Melee turn -- a step's
-- start, one priority decision, or a step's end -- the turns taking units in
-- marker-number order, round and round from the turn worked last
-- (docs/decisions/in-what-order-grand-melees-running-turns-are-asked.md).
-- Every marker whose holder can begin has begun first, the last to begin
-- being the one worked. A turn running alone takes its step whole, as runStep
-- does outside the variant. A priority holder reached with priority for
-- several stacks picks the one this unit's decision is on (chooseStack).
runMarkedUnit :: Game.Type.Game ()
runMarkedUnit = do
  beginReady
  gs <- State.get
  let running = do
        m <- GameState.turnMarkers gs
        Monad.guard (TurnMarker.underWay m)
        pure (TurnMarker.number m)
      order = foldMap (\w -> filter (> w) running) (Turn.workedMarker gs) <> running
  Foldable.for_ (Maybe.listToMaybe order) $ \n -> do
    State.modify' (workOn n)
    chosen <- chooseStack n (ListUtils.nubOrd order)
    State.modify' (workOn chosen)
    runUnit (Foldable.length running == 1)

-- CR 807.5b: the marker whose stack the worked turn's priority holder acts on,
-- asked of them only when another running turn's window has them holding
-- priority too, the worked marker `n` offered first and the rest in `order`.
-- A pass then passes on the chosen stack alone (CR 117.3d).
chooseStack :: Natural.Type.Natural -> [Natural.Type.Natural] -> Game.Type.Game Natural.Type.Natural
chooseStack n order = do
  gs <- State.get
  case (TurnRegisters.turnResume (GameState.turn gs), TurnRegisters.priority (GameState.turn gs)) of
    (TurnResume.InWindow, Just p) | Foldable.elem p (Game.stillPlaying gs) -> do
      let holding m = case Map.lookup m (GameState.parkedTurns gs) of
            Just r -> TurnRegisters.turnResume r == TurnResume.InWindow && TurnRegisters.priority r == Just p
            Nothing -> False
          offered = n :| filter (\m -> m /= n && holding m) order
      case offered of
        _ :| [] -> pure n
        _ -> do
          answered <- Game.choose (Prompt.ChooseTurnMarker (Decide.deciderFor p gs) p offered)
          pure (if Foldable.elem answered offered then answered else n)
    _ -> pure n

-- The worked turn's next unit, or with `alone` the rest of its step. A
-- window's trail is kept on its turn between units (TurnRegisters.loopTrail),
-- so a CR 733.3 loop on one stack is seen across them;
-- Parun.GrandMeleeSpec's "CR 733.3" case is the proof.
runUnit :: Bool -> Game.Type.Game ()
runUnit alone =
  let resumeAt resume =
        State.modify'
          ( \g ->
              g
                { GameState.turn =
                    (GameState.turn g)
                      { TurnRegisters.turnResume = resume
                      }
                }
          )
      finishStep = do
        resumeAt TurnResume.AtStepStart
        endCurrentStep
   in do
        resume <- State.gets (TurnRegisters.turnResume . GameState.turn)
        case resume of
          TurnResume.AtStepStart
            | alone -> enterStep >>= Foldable.traverse_ runStepThatBegan
            | otherwise -> do
                began <- enterStep
                Foldable.for_ began $ \phase -> do
                  started <- startStep phase
                  Foldable.for_ started $ \grants ->
                    if grants
                      then resumeAt TurnResume.InWindow >> Monad.void openPriorityWindow
                      else resumeAt TurnResume.AtStepEnd
          TurnResume.InWindow
            | alone -> do
                State.gets (TurnRegisters.loopTrail . GameState.turn) >>= (\x -> priorityDecisions x Nothing)
                finishStep
            | otherwise -> do
                (window, _) <- State.gets (TurnRegisters.loopTrail . GameState.turn) >>= priorityDecision Nothing
                restarted <- State.gets GameState.restartSignal
                case (window, restarted) of
                  -- A shortcut may have gone on to a later step's window.
                  (PriorityWindow.Open trail, _) -> setTrail trail >> resumeAt TurnResume.InWindow
                  (PriorityWindow.Closed, RestartSignal.Playing) -> resumeAt TurnResume.AtStepEnd
                  _ -> pure ()
          TurnResume.AtStepEnd -> finishStep

-- CR 800.4k / 800.4m / 702.26n: a turn `pid` would have begun and doesn't.
-- It sweeps `pid` alone: a teammate still playing has no turn that would have
-- begun, only one that begins or is skipped (CR 614.10a).
wouldHaveBegun :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
wouldHaveBegun pid gs = expireLastTurn pid (Phasing.orphanSchedule pid (Expiry.dropAtTurnOf pid gs))

-- One seat at a time, bounded by the number of seats, so it terminates even when
-- every seat has departed. The fallback returns the state without beginning a
-- turn, keeping the sweeps already applied. Written as an explicit bounded
-- recursion rather than `cycle`/`head` so it is total; unreachable while the game
-- is running, a game with no survivors already having a Result (CR 104.4a).
--
-- CR 805.4: a seat whose player shares the turn the walk starts from has just
-- taken it, so it is passed with no sweep -- that player's next turn is still to
-- come. A departed seat with a teammate still playing is passed likewise: its
-- turn is the team's, which that teammate begins (dropAtTurnOfTeam sweeps it
-- then) or skips (CR 800.4m, 614.10a).
--
-- CR 500.11: a seat whose turn a skip takes becomes the walk's new start, with
-- the whole bound again, so its teammates are passed with it (CR 805.8) and a
-- skip may land on the seat the walk began from. A mandatory skip spends a
-- Uses.Once row (Parun.EffectLintSpec's "no card skips a turn without limit");
-- an optional one ends on a decline, which CR 733.3 forces in a loop
-- (Parun.Engine.Event's PhaseR arm).
walkToNextTurn :: Int -> PlayerId.PlayerId -> PlayerId.PlayerId -> Game.Type.Game ()
walkToNextTurn seatsLeft anchor seat = do
  gs <- State.get
  Monad.when (seatsLeft > 0) $ do
    let next = nextInOrder (Turn.turnOrder gs) seat
        playing = Game.stillPlaying gs
        teamPlays = Foldable.any (Turn.sharesTurn gs next) playing
    if (next /= anchor && Turn.sharesTurn gs anchor next) || (Foldable.notElem next playing && teamPlays)
      then walkToNextTurn (seatsLeft - 1) anchor next
      else
        if Foldable.elem next playing
          then do
            begins <- Event.beginsPhase (SkipWindow.WholeTurn TurnKind.AnyTurn) next
            if begins
              then -- CR 500.7 / 103.1: this turn IS the ordinary rotation, so
              -- there is nothing left to remember.
                State.modify'
                  ( \g ->
                      beginTurnOf
                        next
                        (dropAtTurnOfTeam next g)
                          { GameState.turn =
                              (GameState.turn (dropAtTurnOfTeam next g))
                                { TurnRegisters.turnAnchor = Nothing
                                }
                          }
                  )
              else walkToNextTurn (Foldable.length (GameState.seating gs)) next next
          else do
            -- CR 702.26n beside CR 800.4m: a row keyed to a seat this
            -- walk passes is rescheduled and phases in at the untap step of
            -- whichever seat the walk lands on. A seat that begins a turn is
            -- nobody's orphan.
            State.modify' (wouldHaveBegun next)
            walkToNextTurn (seatsLeft - 1) anchor next

-- CR 800.4i: a departed player's last turn answers "during their last turn"
-- only until their next turn would have begun, which is here.
expireLastTurn :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
expireLastTurn pid gs = gs {GameState.history = (GameState.history gs) {History.expiredLastTurns = Set.insert pid (History.expiredLastTurns (GameState.history gs))}}

-- CR 611.2a's sweep for a turn that begins: every player who takes it, which
-- under CR 805.4 is the whole team. A departed teammate's turn is one that
-- would have begun (CR 800.4m).
dropAtTurnOfTeam :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
dropAtTurnOfTeam pid gs =
  let playing = Game.stillPlaying gs
      sweepSeat g seat = if Foldable.elem seat playing then Expiry.dropAtTurnOf seat g else wouldHaveBegun seat g
   in Foldable.foldl' sweepSeat gs (filter (Turn.sharesTurn gs pid) (GameState.seating gs))

-- The turn actually begins for `pid`, split out so the CR 800.4k seat walk has
-- exactly one place to land.
beginTurnOf :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
beginTurnOf = beginTurn Nothing

-- beginTurnOf, naming the extra turn beginning by its ExtraTurn.createdAt when
-- this is one, so Event.settleOnsets can settle a delayed ability armed for
-- "that turn" (CR 500.7).
beginTurn :: Maybe Timestamp.Timestamp -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
beginTurn extra pid = newTurn extra pid . closeTurn

-- CR 500.7 / 608.2i: GameState.turn is over. Its log and tallies join the
-- game-long records, and it is left as a turn that has not begun holds it, for
-- newTurn. Grand Melee closes a turn as it ends (takeMarkedTurn), so its "last
-- turn" is the one that ended most recently
-- (docs/decisions/what-this-turn-and-last-turn-read-in-grand-melee.md); every
-- other game, as the next begins (beginTurn).
closeTurn :: GameState.GameState -> GameState.GameState
closeTurn gs =
  let -- `gs` still holds the OUTGOING active players.
      outgoing = Turn.activePlayers gs
   in gs
        { -- The outgoing turn's tallies, cleared together; newTurn and
          -- unbegunRegisters set its position.
          GameState.turn =
            (Turn.clearTallies (GameState.turn gs))
              { -- The outgoing turn's; runStep files the next one's.
                TurnRegisters.asTurnBegan = Nothing,
                -- CR 608.2i is why a log exists at all. It does not say how far back;
                -- the ONE-turn scope is this engine's choice, and a "this game"
                -- question about casts or damage reads pastTurns below instead.
                -- Cleared here and never at cleanup -- cleanup is still part of
                -- this turn, and CR 514.1's discard is itself an event of it.
                TurnRegisters.events = Seq.empty,
                -- Its watermarks, which no stack object outlives a turn to read.
                TurnRegisters.stackedIn = Map.empty,
                -- Cleared with the log they describe, as the boards below are.
                TurnRegisters.scannedThrough = 0,
                TurnRegisters.damageScannedThrough = 0,
                TurnRegisters.stackCaused = Set.empty
              },
          -- Cleared with the log it describes: the settle Engine.advance runs
          -- immediately before this leaves nothing unscanned.
          -- Snapshots.lastKnown is deliberately NOT cleared alongside them: CR
          -- 608.2h's last known information is the substitute identity of an
          -- object that no longer exists rather than history, and a delayed
          -- ability's source (CR 603.7d) outlives the turn it was armed in.
          -- Setup clears it where a NEW game begins.
          GameState.snapshots =
            (GameState.snapshots gs)
              { Snapshots.boardAfterEvent = Map.empty,
                Snapshots.boardBeforeEvent = Map.empty,
                Snapshots.battlefieldWhenTriggered = Map.empty
              },
          GameState.history =
            (GameState.history gs)
              { -- CR 608.2i: the outgoing turn, whole, joins the game's finished
                -- turns before the log holding it is cleared above, for the per-seat
                -- view, for every "last turn" tally a CARD asks (Quantity's
                -- SpellsCast and LifeChanged at WhichTurn.LastTurn, and the draw
                -- tally off the draws filed beside the log), for the
                -- game's casts (Game.castsThisGame) and earlier damage
                -- (Game.damageBeforeThisTurn), and, by its stamp, for the count
                -- the NEXT turn's untap step asks about (CR 502.2,
                -- Game.spellsCastLastTurn) and as each taker's own last turn
                -- (Game.ownLastTurn, CR 805.4). Forced here, so
                -- no record holds the state it was read from.
                History.pastTurns =
                  seq (Foldable.length outgoing) . (History.pastTurns (GameState.history gs) |>) $!
                    PastTurn.MkPastTurn
                      { PastTurn.activePlayers = outgoing,
                        PastTurn.events = TurnRegisters.events (GameState.turn gs),
                        PastTurn.draws = fmap Natural.length (TurnRegisters.drawsThisTurn (GameState.turn gs))
                      }
              }
        }

-- The turn `pid` takes begins in GameState.turn, which closeTurn has left
-- as a turn that has not begun holds them.
newTurn :: Maybe Timestamp.Timestamp -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
newTurn extra pid gs =
  let -- CR 805.4: every player whose turn this is, `pid` alone without the
      -- shared team turns option.
      takers = filter (Turn.sharesTurn gs pid) (GameState.seating gs)
      -- CR 500.1 / Topsy Turvy: the order of the turn's phases, fixed as it
      -- begins (docs/decisions/when-reversing-a-turns-phases-takes-effect.md).
      reversed = PlayerEffect.phasesReversed pid gs
      -- CR 807.4b: the players taking a parked Grand Melee turn, whose
      -- control (CR 724.1b) runs on through this one's beginning.
      parked = Map.elems (GameState.parkedTurns gs)
      elsewhere taker = Foldable.any (\r -> Turn.sharesTurn gs (TurnRegisters.activePlayer r) taker) parked
      begunSoFar = Monad.guard (not (Foldable.null (GameState.turnMarkers gs))) *> [Foldable.sum (Map.findWithDefault Map.empty TurnKind.AnyTurn (GameState.turnsBegun gs))]
   in -- CR 603.7a: the one moment a delayed ability armed for "your next turn"
      -- can learn which turn that is, and an entry whose turn has passed be
      -- retired. Applied to the UPDATED state, both answers being read off this
      -- turn's number and active player.
      Event.settleOnsets extra . promoteControl ControlDuration.UntilTurnEnds takers . dueExtraTurns pid $
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.activePlayer = pid,
                  -- CR 807.4b: in Grand Melee, numbered past every running turn and
                  -- past the count of turns begun, so no two turns share a number.
                  TurnRegisters.turnNumber = 1 + Foldable.foldl' max (TurnRegisters.turnNumber (GameState.turn gs)) (begunSoFar <> fmap TurnRegisters.turnNumber parked),
                  -- CR 500.7: which extra turn this is, for a duration naming it
                  -- (Expiry.DuringExtraTurn); Nothing on an ordinary turn.
                  TurnRegisters.extraTurnUnderWay = extra,
                  TurnRegisters.phase = Turn.firstPhase reversed,
                  TurnRegisters.remaining = Turn.laterPhases reversed,
                  TurnRegisters.phasesReversed = reversed,
                  TurnRegisters.turnResume = TurnResume.AtStepStart
                },
            -- CR 500.7: the turn is one of each taker's turns of the game, and
            -- one of their extra turns if an effect created it.
            GameState.turnsBegun = Turn.countTurnBegun (maybe TurnKind.AnyTurn (const TurnKind.ExtraTurn) extra) takers (GameState.turnsBegun gs),
            -- CR 801.2c: who is in range is fixed as each turn begins, so the
            -- seats emptied during the outgoing turn close up here.
            GameState.departedThisTurn = Set.empty,
            -- CR 724.1: REPLACING the whole map every turn is what ends a prior
            -- control at the next turn's start, each taker's pending control
            -- for the turn being promoted over it below. Replacing is also what
            -- retires a CR 724.2 row a resolution somehow left behind; no
            -- resolution spans a turn boundary, so that is a belt on top of
            -- Parun.Engine.Stack's braces.
            GameState.control = Map.filterWithKey (\p _ -> elsewhere p) (GameState.control gs)
          }

-- CR 500.7: the turn `pid` takes is the one these waiting extra turns follow, so
-- they are now the next to be taken, the most recently created first. A skipped
-- turn never begins and so leaves them waiting (CR 614.10a), as does a departed
-- player's (CR 800.4k).
dueExtraTurns :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
dueExtraTurns pid gs =
  let (due, waiting) = List.partition (Turn.sharesTurn gs pid . ExtraTurn.taker) (GameState.awaitingExtraTurns gs)
   in gs
        { GameState.extraTurns = due <> GameState.extraTurns gs,
          GameState.awaitingExtraTurns = waiting
        }

-- CR 724.1b: each of these players' pending control of this duration becomes
-- live as the turn or combat phase it waited for begins -- each taker's own
-- row under CR 805.4, which CR 805.8's control of a whole team scheduled for
-- every teammate (Resolve.Common.controlledTeam). On top of whatever control
-- is running, which Decide.effective orders by creation (CR 724.1a).
--
-- CR 800.4b: a player who would be controlled by a departed player isn't, so a
-- pending row naming one is spent unpromoted. CR 800.4a's second clause clears
-- the row at the departure itself; this guard answers otherwise.
promoteControl :: ControlDuration.ControlDuration -> [PlayerId.PlayerId] -> GameState.GameState -> GameState.GameState
promoteControl duration takers gs =
  let due = (== duration) . PlayerControl.duration
      playing row = case PlayerControl.decider row of
        Decider.MkDecider d -> Foldable.elem d (Game.stillPlaying gs)
      promoted g taker =
        Foldable.foldl'
          (flip (Common.pushControl taker))
          g
          (filter (\row -> due row && playing row) (foldMap NonEmpty.toList (Map.lookup taker (GameState.pendingControl gs))))
      waiting = Map.mapMaybeWithKey (\p rows -> if Foldable.elem p takers then NonEmpty.nonEmpty (NonEmpty.filter (not . due) rows) else Just rows) (GameState.pendingControl gs)
   in (Foldable.foldl' promoted gs takers) {GameState.pendingControl = waiting}

-- Consume the schedule: the next step becomes current. An empty schedule means
-- the turn is over, so hand off. The turn is data, and this is the only thing
-- that reads its order.
advance :: Game.Type.Game ()
advance = do
  gs <- State.get
  case Seq.viewl (TurnRegisters.remaining (GameState.turn gs)) of
    p :< rest ->
      State.put
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = p,
                  TurnRegisters.remaining = rest
                }
          }
    -- CR 117.5: the turn is over. Settle once more so every event the terminal
    -- step's turn-based actions emitted is scanned BEFORE handoffTurn clears the
    -- log -- an unscanned event discarded at handoff is a lost trigger -- and so
    -- CR 704.3 catches a state-based action those same actions raised. Usually
    -- redundant, the cleanup step's own CR 514.3a check having settled already;
    -- kept because the schedule can empty at a step that is NOT the cleanup step,
    -- CR 500.11's skip over an ending phase dropping it with the rest.
    Seq.EmptyL -> do
      settleForPriority
      handoffTurn

-- One step: turn-based actions, then priority (if the step grants it), then
-- state-based actions, then move on. Bails out as soon as the game has a result.
--
-- CR 807.4b: a Grand Melee game's turns run at once, so there it is one unit
-- of one running turn (runMarkedUnit), and Driver.drive's budget counts units.
runStep :: Game.Type.Game ()
runStep = do
  markers <- State.gets GameState.turnMarkers
  if Foldable.null markers
    then enterStep >>= Foldable.traverse_ runStepThatBegan
    else runMarkedUnit

-- Everything runStep does before a step begins: the step, unless a skip took
-- it (CR 614.1b) and moved on.
enterStep :: Game.Type.Game (Maybe Phase.Phase)
enterStep = crossing $ do
  -- The turn's first step -- its untap step, or the end step of a turn whose
  -- phases are reversed -- is the one reached before fileTurnBegan files the
  -- turn below.
  opening <- State.gets (\gs -> let registers = GameState.turn gs in TurnRegisters.phase registers == Turn.firstPhase (TurnRegisters.phasesReversed registers) && Maybe.isNothing (TurnRegisters.asTurnBegan registers))
  Monad.when opening openTurn
  -- CR 500.12: nothing happens between turns, so the board this turn's first
  -- step opens on is the board as the turn began, whatever skips that step (CR
  -- 500.11) and however many untap steps CR 500.8 adds to the turn.
  State.modify' fileTurnBegan
  -- CR 728.4: the effect that restarts the game finishes resolving just before the
  -- first turn's untap step, so if the previous step unwound on a restart, this is
  -- that untap step. Lower the signal first.
  State.modify' (\gs -> gs {GameState.restartSignal = RestartSignal.Playing})
  -- CR 725.1d / CR 725.2d: if the previous step unwound because an effect ended
  -- the turn or the combat phase, this is the step that rule jumped to -- the
  -- cleanup step for one, the following phase for the other. Lower that signal
  -- too, so this step's own settle and priority round happen normally, which is
  -- where CR 725.1f and CR 725.2f put the abilities that triggered during the
  -- process.
  State.modify'
    ( \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.endTurnSignal = EndTurnSignal.Running
                }
          }
    )
  phase <- State.gets (TurnRegisters.phase . GameState.turn)
  active <- State.gets (TurnRegisters.activePlayer . GameState.turn)
  -- CR 614.1b makes "skip" a replacement effect, and CR 500.11 makes skipping a
  -- step proceeding past it as though it didn't exist. So the question is asked
  -- HERE, of the replacement system, and a `False` answer means the whole of
  -- `runStepThatBegan` never runs -- CR 500.6's triggers never triggering is what
  -- distinguishes that from a step that happened and did nothing (Eon Hub). CR
  -- 614.10 pins the question to this line: `advance` has written the step into
  -- TurnRegisters.phase but records no event and grants no priority, so the step is
  -- scheduled, not started.
  --
  -- TWO questions, in CR 500.1's own order: `Turn.phaseBeginningNow` answers Just
  -- only at a stepped phase's FIRST step, and a main phase raises only the step
  -- question (CR 505.2). Both are asked even when the phase says yes -- Stasis
  -- skipping an untap step must still take it in an unskipped phase.
  --
  -- Asked of `active` alone even under the shared team turns option: CR 805.8
  -- makes a teammate's skip the team's, which Replacement.applies answers.
  beginning <- State.gets Turn.phaseBeginningNow
  phaseBegins <- case beginning of
    Nothing -> pure True
    Just selector -> Event.beginsPhase (SkipWindow.PartOfTurn selector) active
  -- CR 500.8: "during that combat phase" opens or ends here, where its phase is
  -- reached and the skip has been answered.
  -- So does "at the beginning of that combat".
  Monad.when (beginning == Just PhaseSelector.CombatPhase) (State.modify' (Event.reachCombatPhase phaseBegins . Expiry.reachCombatPhase phaseBegins))
  if not phaseBegins
    then Nothing <$ skipWholePhase phase
    else do
      -- CR 724.1b / 614.10a: a control waiting for a combat phase takes hold as
      -- one of that player's begins, a skipped phase never reaching this line.
      -- Scenario
      -- secret-of-bloodbending-waits-past-a-skipped-combat-phase proves the wait.
      Monad.when (beginning == Just PhaseSelector.CombatPhase) $
        State.modify' (\gs -> promoteControl ControlDuration.UntilCombatEnds (Turn.activePlayers gs) gs)
      -- CR 103.8a's skip is the rules', not an effect's, so it is asked FIRST: a
      -- "skip your next draw step" waits for the first occurrence that isn't
      -- skipped (CR 614.10a) instead of being spent here.
      ruleSkips <- State.gets (\gs -> phase == Phase.Beginning BeginningStep.DrawStep && skipsDraw gs)
      begins <- if ruleSkips then pure False else Event.beginsPhase (SkipWindow.PartOfTurn (PhaseSelector.Step phase)) active
      if not begins
        then Nothing <$ skipStep phase
        else pure (Just phase)

-- TurnRegisters.asTurnBegan, once a turn, after Expiry.dropAtTurnOf: an
-- "until your next turn" effect is already gone (Crystalline Resonance's and
-- Tezzeret, Cruel Machinist's rulings, "immediately before your next turn
-- begins"). The record is left unforced. A hand's tokens are no cards there
-- (CR 108.2b), as Count.residents reads it.
fileTurnBegan :: GameState.GameState -> GameState.GameState
fileTurnBegan gs = case TurnRegisters.asTurnBegan (GameState.turn gs) of
  Just _ -> gs
  Nothing ->
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.asTurnBegan =
                Just
                  TurnOpening.MkTurnOpening
                    { TurnOpening.objects = Map.fromList (Maybe.mapMaybe (\oid -> fmap ((,) oid) (Event.lastKnownRecord gs oid)) (Set.toAscList (GameState.battlefield gs) <> filter (\oid -> Game.isCardObject oid gs) (Game.ownedMembers Zone.Hand Nothing gs))),
                      TurnOpening.lives = fmap Player.life (GameState.players gs),
                      TurnOpening.crowns = GameState.crowns gs,
                      TurnOpening.initiative = GameState.initiative gs
                    }
            }
      }

-- CR 500.11: proceed past a SKIPPED PHASE as though it didn't exist -- so the
-- rest of its steps leave the schedule and `advance` picks up whatever CR 500.1's
-- fixed order puts after it. Positional, via Turn.dropRestOfPhase, not a filter:
-- CR 500.8 lets a second combat phase be added later in the same turn, and
-- skipping this one says nothing about that one. Nothing about the skipped phase
-- is announced -- CR 614.6 makes a replaced event one that never happens, and CR
-- 500.6's triggers hang off the CR 603.2b step records this path never reaches.
--
-- TurnRegisters.combat is left ALONE and does not go stale for it: every writer that
-- ADDS to that record runs inside a combat step, so a phase whose steps never
-- begin writes nothing. (Combat.clearAttackedThisStep does run outside one, at
-- every step's end, but a clearer cannot strand anything.) The phase that BEGAN
-- and then lost its last step to a skip is `skipStep`'s case, not this one.
--
-- The ENDING phase is the one whose skip still owes something, and
-- `cleanupSecondAction` says what: the phase never happened, but the turn it was
-- the last of ends all the same.
skipWholePhase :: Phase.Phase -> Game.Type.Game ()
skipWholePhase phase = do
  State.modify'
    ( \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.remaining = Turn.dropRestOfPhase phase (TurnRegisters.remaining (GameState.turn gs))
                }
          }
    )
  Monad.when (Turn.wholePhaseOf phase == Just PhaseSelector.EndingPhase) cleanupSecondAction
  advance

-- CR 514.2's second turn-based action, whole: marked damage is removed and every
-- "until end of turn" and "this turn" effect ends, SIMULTANEOUSLY. Three sweeps
-- -- one over marked damage, one over the stored-effect carriers, one over the
-- mana pools -- in an order CR 703.4p leaves unobservable, because they are one
-- action.
--
-- Shared by the cleanup step that normally runs it and by CR 500.11's skip of the
-- whole ending phase, which is the road that removes that step: CR 611.2a states
-- the duration as the TURN, and the turn is over whether or not its cleanup step
-- ran. CR 725.2d is the nearer analogy: an ended combat phase expires its "until
-- end of combat" effects though its last step is skipped (Resolve's EndCombatPhase
-- arm). CR 725.1d skips nothing here, routing an ended turn THROUGH the cleanup step.
--
-- Run whole here by reading
-- (docs/synthetic-readings/whether-a-skipped-ending-phase-removes-marked-damage.md):
-- CR 611.2a ends the durations with the turn, and CR 614.10a alone would leave
-- the damage, so a 5/4 with 3 marked damage whose pump ended alone would revert
-- to a 2/1 that CR 704.5g destroys. Scenario
-- cr-514-2-a-pumped-creature-with-damage-marked-on-it-neither-dies-to-its-own-shrinking
-- pins the reading.
--
-- CR 514.1's discard to hand size is NOT here. It is the cleanup step's FIRST
-- turn-based action, scheduled separately from this one, so CR 614.10a takes it
-- with the skipped step.
--
-- CR 500.5's pool empty is not run either, being that same rule's turn-based
-- action (CR 703.4q) at the end of a step that did not happen. The mana
-- Mana.endManaRetention hands back is ordinary, so the next step or phase that
-- does end takes it; no player receives priority in between, CR 502.4 giving the
-- untap step none. Scenario
-- cr-514-2-retained-mana-is-not-spendable-once-the-skipped-turn-is-over proves that.
--
-- In Grand Melee, every permanent and pool, other turns running or not: CR
-- 514.2's "all" and CR 500.5's "a player's mana pool" name no marker.
--
-- One event group (Event.simultaneously), whose control changes are sampled
-- inside it: a "this turn" delayed trigger the sweep ends sees them, its
-- duration ending in the same action (Expiry.dropAtCleanup).
cleanupSecondAction :: Game.Type.Game ()
cleanupSecondAction = Event.simultaneously $ do
  State.modify' Damage.removeAllDamage
  State.modify' Expiry.dropAtCleanup
  Monad.void Event.sampleControl
  State.modify' Mana.endManaRetention

-- CR 614.1b / CR 500.11: THIS STEP is skipped -- proceed past it as though it
-- didn't exist. Nothing step-grain happens: no CR 603.2b record, no turn-based
-- actions, no priority, and none of runStepThatBegan's end-of-STEP sweeps.
--
-- A phase whose LAST step is skipped is still a phase the game LEAVES, though,
-- and CR 500.5 read on the phase grain is owed there. CR 725.2e is the CR making
-- exactly that split: "even though the combat phase ends, 'at end of combat'
-- triggered abilities don't trigger because the end of combat step is skipped."
-- The phase ends; the step does not happen. Without this the phase-grain work
-- was reachable only from inside the very step a skip removes, so an "until end
-- of combat" animation never wore off, an UntilEndOfCombat mana retention stood
-- until CR 514.2's cleanup backstop, and TurnRegisters.combat was never emptied.
--
-- The pool goes with it, `endPhase` carrying CR 500.5's "Then any unspent mana
-- ... empties": that clause attaches to a step OR PHASE ending, and a phase is
-- what ends here. Ending an "until end of combat" retention without taking the
-- mana would leave it spendable in the phase after, which is the whole of what
-- the retention was keeping it for.
--
-- No CR 704.3 check: that rule keys the sweep to a player receiving priority,
-- and a skipped step grants none. The next step's own check, which runs ahead of
-- its priority round, catches whatever the sweeps here raised.
skipStep :: Phase.Phase -> Game.Type.Game ()
skipStep phase = do
  Foldable.traverse_ endPhase (Turn.phaseEndingAt phase)
  advance

-- CR 500.5 whole, read on the PHASE grain, plus CR 511.3's removal from combat:
-- exactly what the game owes as it LEAVES a phase, wherever it leaves from.
-- Shared by runStepThatBegan and by skipStep, because the two roads out of a
-- phase are required to agree and used not to.
--
-- Takes the window that is ENDING and not the step, so the two sweeps below test
-- equality against the phase Turn.phaseEndingAt named and against nothing else
-- (CR 500.5a: an "until end of combat" effect does not expire when the end of
-- combat step ends AS A STEP).
--
-- The pool empty is INSIDE this rather than after it, and that is what keeps the
-- order the CR fixes: CR 500.5's "Then any unspent mana ... empties" is ONE
-- action for a step-and-phase that end together, so on the ordinary road this
-- runs it and runStepThatBegan runs it only for a step whose phase does not end.
-- Emptying twice around Combat.clearCombat would not be idempotent --
-- Mana.emptyManaPools reads Parun.Engine.PlayerEffect.keepsUnspentMana, whose
-- "as long as" gate (CR 611.3a) is a live read of the board.
--
-- Phase-generic rather than combat-shaped, deliberately: Turn.phaseEndingAt is
-- CR 500.5's own grain and answers on every stepped phase -- Turn.lastStepOf
-- makes the draw step the beginning phase's last, and Fatigue skips exactly that
-- -- so a beginning-phase-scoped duration would be swept here the day one
-- exists. Only CR 511.3 is combat-shaped, that rule naming the combat phase.
endPhase :: PhaseSelector.PhaseSelector -> Game.Type.Game ()
endPhase ending = do
  State.modify' (Expiry.dropAtEndOf ending)
  -- CR 500.5a's UNIT-axis half: a mana unit's "until end of combat" retention
  -- (ManaRetention.UntilEndOfCombat) is not a stored effect, so the Expiry sweep
  -- above cannot see it. Beside that sweep and ahead of every caller's pool
  -- empty, which is CR 500.5's own order -- ending it AFTER emptyManaPools would
  -- carry the mana one boundary too far.
  State.modify' (Mana.endRetentionAtEndOf ending)
  -- CR 703.4q: emptying the pool is a turn-based action that does not use the
  -- stack, and CR 500.5's "Then" puts it AFTER the expiries above. This line says
  -- only WHEN; WHICH mana empties is Mana.emptyManaPools', off both retention
  -- carriers -- per player (Upwelling) and per unit (Shizuko, Caller of Autumn) --
  -- and CR 119.3's life loss a static may charge for it rides there too (Yurlok
  -- of Scorch Thrash).
  -- The ordering against a retention that ENDS at this same boundary is
  -- observable, and both carriers are read live: one swept afterwards would keep
  -- the pool across a boundary it no longer covers.
  Mana.emptyManaPools (Resolve.settleWith playSubgame)
  -- CR 511.3: as soon as the end of combat step ends, creatures, battles and
  -- planeswalkers are removed from combat -- so this belongs at the END of that
  -- step and not in runTurnBasedActions, CR 511.1 giving the step no turn-based
  -- action at all. Start versus end is observable: creatures stay attacking for
  -- the whole of an end of combat step that runs, including the priority round
  -- where an instant may still read them (Kill Shot).
  --
  -- Keyed to the ending PHASE rather than to Phase.Combat EndOfCombat, which is
  -- the same set of moments (Turn.lastStepOf makes that step the combat phase's
  -- last) said in CR 511.3's own terms -- and the terms CR 725.2d uses for a
  -- combat phase an effect ends part-way through.
  Monad.when (ending == PhaseSelector.CombatPhase) (State.modify' Combat.clearCombat)

-- The body of a step that was not skipped, split out only so `runStep`'s CR
-- 614.1b check reads as a guard rather than as a nesting level: the step's
-- start, its priority window if it grants one, then its end.
runStepThatBegan :: Phase.Phase -> Game.Type.Game ()
runStepThatBegan phase = startStep phase >>= finishBegunStep

-- A begun step's priority window, if it grants one, then its end: nothing if
-- the game ended as it began (startStep's Nothing). The step ended is the
-- current one, which a shortcut may have made a later one (CR 733.2a).
finishBegunStep :: Maybe Bool -> Game.Type.Game ()
finishBegunStep started = Foldable.for_ started $ \grants -> do
  Monad.when grants priorityLoop
  endCurrentStep

endCurrentStep :: Game.Type.Game ()
endCurrentStep = crossing (State.gets (TurnRegisters.phase . GameState.turn) >>= endStep)

-- | The rest of the game from a combat declaration: the step's turn-based
-- action run again, the step finished, and play on to a result. A search bot
-- restarts a sampled world here (Parun.Play.Search). Only the first
-- declaration of a declare attackers or declare blockers step (CR 508.1,
-- 509.1) resumes right: Combat.declareAttackers and Combat.declareBlockers
-- change nothing before asking it but what they set again. Not one inside a
-- subgame or a turn marker's unit, and not a later defending player's.
resumeTurnBasedAction :: Game.Type.Game Result.Result
resumeTurnBasedAction = do
  -- What was asked before the declaration is not known here.
  setTrail LoopTrail.empty
  phase <- State.gets (TurnRegisters.phase . GameState.turn)
  runTurnBasedActions phase
  afterTurnBasedActions phase >>= finishBegunStep
  playGame

-- Everything a step does before its priority window: Nothing if the game ended
-- first, else whether the step grants priority (CR 117.3a).
startStep :: Phase.Phase -> Game.Type.Game (Maybe Bool)
startStep phase = crossing $ do
  -- CR 104.4b: a loop may run through turns or steps rather than the stack.
  State.modify' (\gs -> Game.overBookkeeping (LoopTally.stepBegan phase (Set.fromList (Game.allStacks gs))) gs)
  -- CR 603.2b: the step began. Recorded BEFORE the step's turn-based actions, so
  -- the first priority boundary of this step scans it. No player receives priority
  -- during the untap step (CR 502.4), so an ability that triggers then is held
  -- until upkeep, where CR 503.1a puts it on the stack first.
  --
  -- One beginning, naming the active player, however many share the turn: CR
  -- 805.4d's once-per-player fan-out is the trigger scan's
  -- (Parun.Engine.Event.Trigger.stepTriggerPlayers).
  State.modify' (\gs -> Event.recordEvent (GameEvent.StepBegan (StepBegan.MkStepBegan phase (TurnRegisters.activePlayer (GameState.turn gs)))) gs)
  -- CR 702.57b: a step or phase that isn't an upkeep ends the reveal for good, so
  -- an upkeep added later in the turn doesn't bring it back.
  Monad.when (phase /= Phase.Beginning BeginningStep.Upkeep) $
    State.modify' (\gs -> Event.closeReveal (RevealWindow.DuringUpkeep (TurnRegisters.turnNumber (GameState.turn gs))) gs)
  -- CR 614.10b: an action a skip put after it is the first thing that happens
  -- during the next step, phase or turn to actually occur, which begins here
  -- (Time Vault's ruling: "before anything else happens in the next turn").
  skipped <- State.gets (StoredEffects.pendingSkipEffects . GameState.stored)
  State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingSkipEffects = Seq.empty}})
  Foldable.traverse_ (Resolve.runDamageRewriteEffect playSubgame . PendingSkipEffect.pending) skipped
  -- CR 702.30a's clock, advanced HERE and not in `runTurnBasedActions`: CR 503.1
  -- gives the upkeep step no turn-based actions, and this is bookkeeping rather
  -- than one of CR 703.4's list in any case. It must run
  -- before the first priority boundary of this step, which is what gathers the
  -- beginning-of-upkeep triggers CR 603.4 then reads the clock for. The sample
  -- first, because no player receives priority during the untap step (CR 502.4),
  -- so a permanent that arrived there has no Gained entry yet.
  Monad.when (phase == Phase.Beginning BeginningStep.Upkeep) $ do
    _ <- Event.sampleControl
    State.gets Turn.activePlayers >>= Foldable.traverse_ advanceControlClock
  -- CR 611.2a: "until the beginning of your next upkeep" and "until
  -- your next end step" end here, before this step's first priority boundary
  -- puts its triggers on the stack (CR 117.3a), for every active player (CR
  -- 805.4). After the upkeep's control sample above. A skipped step (CR
  -- 500.11) never begins, so the duration runs on to the next one that does.
  State.gets Turn.activePlayers >>= Foldable.traverse_ (State.modify' . Expiry.sweep . Expiry.StepOf . StepBegan.MkStepBegan phase)
  runTurnBasedActions phase
  afterTurnBasedActions phase

-- Everything a step does between its turn-based actions and its priority
-- window: startStep's answer.
afterTurnBasedActions :: Phase.Phase -> Game.Type.Game (Maybe Bool)
afterTurnBasedActions phase = do
  -- Asked BEFORE the CR 704.3 check below. For every step but one the order is
  -- free -- this line is pure there -- and for the cleanup step it is forced: CR
  -- 704.3's last sentence keys that step's outcome to the step's FIRST check, so
  -- nothing may act ahead of CR 514.3a's. Running the ordinary check first buries
  -- the creature CR 514.2 just dropped to zero toughness (CR 704.5f), and CR
  -- 514.3a then finds a settled board and grants nothing.
  grants <- grantsPriorityNow phase
  -- CR 704.3, the step's own check, taken as the settle a player is about to
  -- get priority after, so CR 603.8 reads the board a turn-based action (combat
  -- damage) left before the check buries anything (Trigger.holdBoard).
  -- Nothing is left for a cleanup step that grants, since `grantsPriorityNow`
  -- has just settled it to a fixpoint. A step that grants none checks nothing:
  -- CR 704.3 checks only where a player would get priority, and the cleanup
  -- step's first check is `cleanupException`'s. So a state the untap step
  -- leaves (CR 502.4) is the upkeep settle's first board, which is how CR
  -- 603.8 sees it; data/scenarios/trigger's Teferi's Curse scenario proves it.
  Monad.when grants (Monad.void performSettle)
  finished <- State.gets (Maybe.isJust . GameState.result)
  pure (if finished then Nothing else Just grants)

-- Everything a step does after its priority window, as it ends.
endStep :: Phase.Phase -> Game.Type.Game ()
endStep phase = do
  restarted <- State.gets GameState.restartSignal
  case restarted of
    -- CR 728.4: a restart replaced the game during this step's priority round.
    -- Unwind. `advance` in particular MUST NOT run -- it would pop the FRESH
    -- schedule and skip turn 1's untap step entirely.
    RestartSignal.Restarted -> pure ()
    RestartSignal.Playing -> do
      -- CR 500.5, whole and in its own order: as a step or phase ends, effects
      -- lasting until the end of it expire, then any unspent mana empties. TWO
      -- windows end here, not one, and CR 500.5a is why: an "until end of
      -- combat" effect expires at the end of the combat PHASE, not at the
      -- beginning of the end of combat step (CR 511.2), so such an animation is
      -- live for the whole of that step. The step is swept before the phase, CR
      -- 500.1 nesting the one inside the other; nothing observes the order.
      State.modify' (Expiry.dropAtEndOf (PhaseSelector.Step phase))
      -- Everything the ending PHASE owes -- CR 500.5's phase-grain expiries, CR
      -- 703.4q's pool and CR 511.3's removal from combat -- shared with
      -- skipStep so that the two roads out of a phase cannot drift apart. It
      -- carries CR 500.5's pool empty, which is why the DEFAULT is the arm that
      -- runs it here: a step whose phase ends with it empties the pool once, in
      -- the rule's own "Then" position.
      maybe (Mana.emptyManaPools (Resolve.settleWith playSubgame)) endPhase (Turn.phaseEndingAt phase)
      -- CR 508.6 read on CR 500.1's span: the step-scoped half of the attack
      -- record ends with the step, so this runs at EVERY step's end and not
      -- just at combat's. See Parun.Engine.Combat.clearAttackedThisStep for why
      -- the wider reach is the point rather than laziness.
      State.modify' Combat.clearAttackedThisStep
      -- CR 508.8: drop the two combat steps that have nothing to do if nobody
      -- attacked. Asked as the declare attackers step ENDS, not when its
      -- turn-based action finishes, because the rule's second clause -- put onto
      -- the battlefield attacking -- can only happen in the priority round this
      -- line sits after (Hanweir Garrison). NOT guarded by `live`: a turn
      -- with no active player declares no attackers, CR 508.8's own condition.
      Monad.when (phase == Phase.Combat CombatStep.DeclareAttackers) (State.modify' Combat.skipEmptyCombat)
      -- No CR 704.3 check as the step ends: no player gets priority here, so a
      -- state this step's end leaves waits for the next step's settle, which
      -- keeps its board for CR 603.8. The Teferi's Curse scenario proves it as
      -- the untap step ends.
      stillFinished <- State.gets (Maybe.isJust . GameState.result)
      Monad.unless stillFinished advance

-- Whether THIS step grants a priority round. Every step but one answers from the
-- phase alone (Turn.grantsPriority); the cleanup step's answer is CR 514.3
-- qualified by CR 514.3a's exception, a question about the board.
grantsPriorityNow :: Phase.Phase -> Game.Type.Game Bool
grantsPriorityNow phase = case phase of
  Phase.Ending EndingStep.Cleanup -> cleanupException
  _ -> pure (Turn.grantsPriority phase)

-- CR 514.3a: the cleanup step checks whether any state-based actions would be
-- performed or any triggered abilities are waiting; if so, those are performed
-- and placed, the active player gets priority, and once the stack is empty and
-- all players pass another cleanup step begins. Checking and performing are ONE
-- act here: `performSettle` is precisely CR 117.5's loop and reports whether it
-- did either, and the two orders are indistinguishable.
--
-- WHY THIS TERMINATES, given that a cleanup step can schedule another one: the
-- chain advances only on new work and the settle is idempotent. NOT bounded in
-- general, and Magic does not bound it either -- an ability triggering at the
-- beginning of each cleanup step loops forever, and CR 104.4b's draw, which
-- `checkMandatoryLoop` applies heuristically, is the rules' answer.
cleanupException :: Game.Type.Game Bool
cleanupException = do
  fired <- performSettle
  Monad.when fired $
    -- Scheduled HERE, before the priority round, exactly as CR 510.4's second
    -- combat damage step is -- indistinguishable either way, CR 500.8's phase
    -- splice landing behind this step regardless.
    State.modify'
      ( \gs ->
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.remaining = Turn.spliceStep (Phase.Ending EndingStep.Cleanup) (TurnRegisters.remaining (GameState.turn gs))
                  }
            }
      )
  pure fired

-- Ordinarily terminates because libraries are finite, each turn draws at most one
-- card, and drawing from an empty library is a loss (CR 704.5b). That argument
-- rests on the DRAW step being reached, and a CR 614.1b skip of it suspends it,
-- exactly as a real Stasis lock suspends a real game.
--
-- `checkMandatoryLoop` at this loop's head is the backstop for every repetition
-- the argument does not cover, and it is a HEURISTIC rather than a bound: a game
-- two players CAN still act in is left alone, so a Stasis lock is not ended by it
-- either. `Parun.GameSpec`'s "a mandatory loop (CR 104.4b)" group holds both
-- halves; CR 514.3a's extra CLEANUP steps argue for themselves.
playGame :: Game.Type.Game Result.Result
playGame =
  let loop = do
        Departure.checkMandatoryLoop
        outcome <- State.gets GameState.result
        case outcome of
          Just r -> pure r
          Nothing -> do
            runStep
            loop
   in loop

-- CR 730: play a subgame as a FUNCTION CALL. Built from the parent's library
-- cards and commanders (CR 730.2 / 730.2c), then run LIFTED into the parent's
-- StateT, so its prompts flow through the SAME Program interpreter and Replay
-- fold and a transcript stays replayable across one. The parent GameState sits
-- untouched in the outer frame (CR 730.1a); at the end cards funnel back to
-- their owner's library (CR 730.5) and vanguards and commanders to the command
-- zone (CR 730.5b, CR 730.5c). Nesting terminates: each level's library comes from the parent's at
-- cast time, so depth is bounded by |library| / 7.
--
-- CR 730.4 runs the other way too: a subgame's wish reaches the main game's
-- cards, and CR 730.4a takes each one it finds out of the main game.
-- Setup.subgameStateFrom hands the subgame a SNAPSHOT of those cards rather than
-- the parent itself, Event.bringInFrom records which of them crossed,
-- and their departures are applied to the parent below, once the subgame has
-- ended -- exact rather than late, since CR 730.1a discontinued the main game
-- throughout. Setup.applyCrossings carries that argument in full.
--
-- Of CR 730.2a-c and CR 730.5a-c's command-zone residents, commanders,
-- vanguards and the supplementary decks are the kinds Setup carries both ways,
-- dungeons ride Player.dungeons rather than the command zone, and a conspiracy
-- stays in the main game, which is CR 730.2's "no other cards ... are moved".
playSubgame :: Game.Type.Game Result.Result
playSubgame = do
  parent <- State.get
  -- CR 730.2: randomly determine which player goes first. The engine asks; the
  -- interpreter rolls. Only the players still in the main game are in the subgame
  -- (CR 730.4). Not asked when the answer is forced.
  starter <- Maybe.fromMaybe (TurnRegisters.activePlayer (GameState.turn parent)) <$> Game.drawAmong Prompt.RandomFirstPlayer (Game.stillPlayingInOrder parent)
  -- CR 100.6a: the match's subgame tally, raised BEFORE the subgame is built
  -- so the subgame it counts is inside its own answer (Shahrazad and Sindbad's
  -- "if there haven't been any subgames this match" is false inside the subgame
  -- it started), and raised on the PARENT, which is the state the main game
  -- resumes from under CR 730.5.
  State.modify' (\g -> g {GameState.match = (GameState.match g) {MatchScope.subgamesThisMatch = 1 + MatchScope.subgamesThisMatch (GameState.match g)}})
  counted <- State.get
  let sub0 = Setup.subgameStateFrom starter counted
  -- CR 730.1a: every question the subgame raises passes outward through this
  -- frame, the one place that knows both games, so this is where the parent is
  -- pushed onto the tag -- once per level a nested question climbs (CR 730.6).
  -- The CR 730.2 roll above is deliberately NOT wrapped: it is asked before the
  -- subgame's state exists, in the main game.
  (result, finalSub) <-
    Trans.lift
      ( Program.mapProgram
          (Asked.under parent)
          (State.runStateT (Setup.startGameFromCards (Resolve.performHandAction playSubgame) Set.empty >> playGame) sub0)
      )
  -- CR 730.4a. This frame is the only one holding both games, which is why the
  -- departures are applied from here and not from inside either of them
  -- (CR 730.1a).
  --
  -- BEFORE the funnel, so funnelBack's keptParentObjects reads a parent the card
  -- has already left rather than one it has to be kept out of. The order is
  -- load-bearing on two counts, not one. First, the deletion itself: swapping
  -- the two lines still leaves the whole suite green, since funnelBack keeps
  -- the crossed object rather than reviving it, so applying the crossings
  -- afterwards deletes exactly the same id from exactly the same zones -- what
  -- would end THAT coincidence is funnelBack ever MINTING for a parent id, the
  -- way the recovery path already does for a player who departed inside the
  -- subgame (`recovered`), which would resurrect a crossed card the moment one
  -- of those ids could also cross. Second, and observable today: applyCrossings'
  -- `filed` takes CR 608.2h last known information by projecting the crossed
  -- object against the running board (Parun.Engine.Setup.applyCrossings), and
  -- funnelBack rebuilds every library from scratch and merges the subgame's
  -- returned cards into GameState.objects. Run applyCrossings after funnelBack
  -- and `filed` would file last known power/toughness for any
  -- characteristic-defining ability that counts cards in a LIBRARY (CR 604.3)
  -- against a board whose libraries have already been rebuilt.
  State.modify' (Setup.applyCrossings finalSub)
  State.modify' (Setup.funnelBack finalSub)
  State.modify' (Setup.followHome counted)
  -- CR 730.5: each player who was IN the subgame takes the traditional cards they
  -- own back to their main-game library and shuffles.
  seated <- State.gets Game.stillPlayingInOrder
  Foldable.for_ seated Event.shuffleLibrary
  -- CR 730.5a: and their supplementary decks.
  Foldable.for_ seated (\pid -> Foldable.for_ [minBound .. maxBound] (\x -> Game.shuffleSideDeck x pid))
  pure result

-- CR 405.6c / 605.4a: the mana-ability performer every payment the live loop
-- drives takes, with playSubgame as its runner.
performManaAbility :: ManaAbilityPerformer.ManaAbilityPerformer
performManaAbility = Resolve.performManaAbility playSubgame

playFrom :: NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> Game.Type.Game Result.Result
playFrom matchup = do
  Setup.newGame (Resolve.performHandAction playSubgame) matchup
  playGame
