{-# LANGUAGE Safe #-}

-- | CR 702.26, phasing, and the CR 502.1 / 703.4a turn-based action that is its
-- whole engine: immediately after the untap step begins, every phased-in
-- permanent with phasing the active player controls phases out, and every
-- phased-out permanent that player controlled when it phased out phases in.
--
-- Parun.Engine.Daytime's sibling in shape as much as in position: both are a
-- keyword (CR 702.26 here, CR 702.145 there) whose entire content is a rule the
-- untap step runs, so neither mints an ability and Parun.Engine.Keyword answers
-- both with []. Kept out of Parun.Engine.Engine for the reason Parun.Engine.Saga
-- gives: that module owns WHEN a turn-based action runs, not what one means.
--
-- The state this module maintains is GameState.phasedOut, and the shape of that
-- field is the load-bearing design call here. CR 702.26b says a phased-out
-- permanent "is treated as though it does not exist", excepting only rules that
-- specifically mention phased-out permanents. Parun spells that by MOVING the
-- object out of GameState.battlefield into GameState.phasedOut rather than
-- flagging it in place, so every one of the fifty-odd readers that walks the
-- battlefield -- the projection, targeting, the state-based actions, combat,
-- cost payment, the trigger gatherer -- gets rule 702.26b's answer without
-- knowing phasing exists. Only the rules on the far side of the "except" name
-- the new field (Parun.Types.GameState.phasedOut), and they are: this module,
-- CR 901.11's planeswalk marking a CR 610.4 row due
-- (Parun.Engine.MoveDuration.markPlaneswalked),
-- CR 702.26k's leaves-the-game clause in
-- Parun.Engine.Game.removeFromZones, CR 702.26e's resolution-time freeze in
-- Parun.Engine.Resolve.Common.frozenAffected, CR 702.26n's reschedule below,
-- CR 702.26f's baked-object read in Parun.Engine.Count.playersFor, and CR
-- 514.2's damage sweep -- which is on that list by rule and not by code, since
-- Parun.Engine.Damage.removeAllDamage clears every object rather than every
-- permanent and so covers a phased-out one without naming it.
--
-- A "can't phase in" is the other effect on that far side, stored
-- (Prohibition.Phase In, Teferi, Timeless Voyager) or printed
-- (RestrictedAction.PhaseIn, read through Affected.MatchingAnywhere, whose
-- set has no battlefield gate): `held` asks both. CR 702.26b's "except"
-- leaves it standing, as an effect naming the permanent as phased out. A
-- "can't phase out" (Prohibition.Phase Out, Ertai's Familiar) is asked by
-- `stuck`, on the near side.
--
-- The object itself does NOT move zones, which is CR 702.26d: Object.zone stays
-- Zone.Battlefield, nothing goes through Parun.Engine.Event's zone-change funnel,
-- and so no zone-change ability triggers and no object gets a new incarnation.
-- Counters and tokens ride along untouched for the same reason -- rule 702.26d
-- names both -- and marked damage rides along because this module writes two
-- Set/Map memberships and nothing else. Rule 702.26d does NOT mention damage;
-- what governs it is CR 514.2, which sweeps phased-out permanents along with the
-- rest and so leaves no mark to survive a turn.
--
-- CR 702.26g's indirect half is the second thing this module maintains, and it
-- is why GameState.phasedOut holds a Parun.Types.PhasedOut rather than a bare
-- player: a row says which of rule 702.26's schedules its permanent is on, and
-- only the direct ones are read by CR 702.26a's phase-in half. Going OUT, the
-- attachment is not touched by either half -- CR 702.26i needs Object.attachedTo
-- intact -- and nothing clears it meanwhile: Parun.Engine.Sba's CR 704.5n/704.5p
-- detach sweep classifies only battlefield permanents and so cannot see a
-- phased-out one, and Parun.Engine.Event's zone-change funnel is what CR 702.26d
-- keeps phasing out of. Coming back, `hostRemains` is rule 702.26i's own
-- condition and the one thing that does clear it.
--
-- Either of two things starts a phase-out, and `phaseOutSet` is both of their
-- one performer: CR 502.1's turn-based action, and Effect.PhaseOut -- Reality
-- Ripple's "target artifact, creature, or land phases out", or Unyaro's "phase
-- out until a player planeswalks" (CR 610.4, a PhasedOut.Until row that
-- `phaseInDue` returns) -- resolved by Parun.Engine.Resolve. It goes through no
-- zone-change funnel, which is CR 702.26d; what it records is one
-- GameEvent.PermanentActed per permanent that phased (PermanentAction.PhaseOut
-- and PhaseIn), for CR 603.2's "whenever this phases out", with the board before
-- the phasing filed for CR 603.10b's look-back
-- (Parun.Engine.Event.Record.fileBoardBefore). Effect.PhaseOut's `phasingIn`
-- is the one effect phasing a permanent in off every schedule (Time and Tide),
-- in the same event as its phase-out: `phaseTogether`, the turn-based action's
-- own performer.
--
-- CR 702.26n's second sentence is the third thing this module maintains, and the
-- one schedule that is not read off the untap step's own player: a permanent
-- that phased out under a player who has since LEFT phases in "during the next
-- untap step after that player's next turn would have begun". `orphanSchedule`
-- is the moment CR 800.4k decides that turn does not begin, and the
-- PhasedOut.Orphaned row it writes is what `phasingIn` then takes at whatever
-- untap step comes next. Rule 702.26n's first sentence names two things. CR
-- 702.26k's leaving the game is Parun.Engine.Game.removeFromZones. CR 800.4a's and
-- CR 800.4c's exiles are Parun.Engine.Departure.controlledBy, which searches
-- GameState.phasedOut too, and Departure.exilePhasedOut. Parun.PhasingSpec's "CR
-- 702.26n a phased-out permanent its departed controller doesn't own is exiled at
-- once" and its CR 800.4c sibling prove them.
--
-- CR 702.26f, one of the two continuous-effect consequences of being gone, needs
-- nothing here. A "for as long as" duration (CR 611.2b) counting the
-- battlefield ends by phaseOut's Set.delete below; one reading a baked object's
-- controller or owner (PlayerRef.HolderOfObject) ends
-- because Parun.Engine.Count.playersFor answers nothing for a phased-out object,
-- which puts that reader on the far side of the "except" too.
-- Parun.Engine.Expiry.sweepConditional DELETES rather than suspends, which is
-- rule 702.26f's second sentence. The scenarios
-- data/scenarios/phasing/cr-702-26f-a-for-as-long-as-duration-ends-when-its-permanent-phases-out.json
-- and cr-702-26f-a-duration-reading-its-permanent-s-controller-ends-when-it-phases-out.json
-- beside it are the proof.
--
-- CR 702.26e, the other: a resolving effect's frozen set (CR 611.2c) names an
-- object by id, which a group slot like `self` reaches whether or not it is
-- phased out, so Parun.Engine.Resolve.Common.frozenAffected drops it there. A
-- static ability's set needs nothing: it is re-derived every projection (CR
-- 611.3a), which walks only GameState.battlefield.
module Parun.Engine.Phasing where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Engine.Soulbond as Soulbond
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

-- | CR 502.1 / 703.4a / 702.26a: the untap step's first turn-based action, for
-- the player whose untap step it is.
--
-- "This all happens simultaneously" is why both halves are read off the SAME
-- state before either is written. It would be observable even with one set
-- empty: phasing out first and then asking what to phase in would find the
-- permanents this very action just removed and put them straight back, so a
-- creature with phasing would never actually leave.
--
-- No zone-change ability triggers here (CR 702.26d), nothing chooses anything,
-- and no state-based action is checked -- CR 502.4 gives no player priority
-- during the untap step, so the next check is the upkeep's. That is what lets
-- this be a pure GameState -> GameState rather than a Game action. The phasing
-- is one event group: what phases out and what phases in do so simultaneously,
-- each recorded as it acted, and a phase-out or phase-in trigger waits for the
-- upkeep (CR 502.4).
--
-- CR 723.3c's "or phases in prepared" is the one thing that happens after the
-- phasing itself: Parun.Engine.Prepare.mintOnPhasedIn runs over the returning
-- list once every return has been written, which is the rule's own order -- the
-- copy is minted for a permanent that has phased in. The two halves cannot mint
-- for each other whichever way round: a permanent phasing OUT in this event was
-- phased in before it and is not on the returning list.
--
-- The order is the rule's, kept as a fence rather than proven: no card in the
-- pool both prepares and phases. It is not free of consequence, though -- one of
-- the two things the mint reads is the permanent's CONTROLLER, and a layer-2
-- control grant bounded by the battlefield (Affected.AttachedPlayerControls,
-- Synthetic Puppeteer's Yoke) answers differently before the return is written
-- than after. Its copiable values do not: those come off
-- Parun.Engine.Game.lookupObject rather than off battlefield membership.
phasingEvent :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
phasingEvent pid gs = phaseTogether pid Nothing Nothing (Set.fromList (phasingOut pid gs)) (phasingIn pid gs) gs

-- | One phasing event: `leaving` phases out (phaseOutSet) and `returning`
-- phases in, simultaneously. Both are read by the caller off the state BEFORE
-- either is written, which is what keeps a permanent phasing in from phasing
-- straight back out (phasingEvent's haddock). Shared by CR 702.26a's
-- turn-based action and Effect.PhaseOut's `phasingIn` (Time and Tide), so the
-- two cannot disagree about what a phasing event is. `returning` is
-- `returningOf`'s answer.
--
-- Nothing returning is phaseOutSet alone, which opens a group only when
-- something actually phases out.
phaseTogether :: PlayerId.PlayerId -> Maybe ReturnEnding.ReturnEnding -> Maybe TapState.TapState -> Set.Set ObjectId.ObjectId -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
phaseTogether fallback ending phasesIn leaving returning gs
  | Foldable.null returning = phaseOutSet fallback ending phasesIn leaving gs
  | otherwise =
      let phased = Event.simultaneouslyPure (\g -> recordActs PermanentAction.PhaseIn returning (Foldable.foldr phaseIn (phaseOutSet fallback ending phasesIn leaving g) returning)) gs
       in Foldable.foldr Prepare.mintOnPhasedIn phased returning

-- | CR 702.26b: `hosts` phase out, and -- CR 702.26g -- so does everything
-- attached to them. The whole of "phasing out" for both of the two things that
-- can start it: CR 502.1's turn-based action above, and an effect that says so
-- (Parun.Engine.Resolve's Effect.PhaseOut arm). Shared rather than duplicated
-- because CR 702.26g's closure and CR 702.26h's tie-break are the same rules
-- whichever asked, and two copies could disagree about them.
--
-- `fallback` is the player a row names when the projection can no longer place a
-- permanent -- the active player for the turn-based action, the resolution's
-- controller for an effect. Unreachable either way: everything in `leaving` is on
-- the battlefield at this moment, which is what makes heldBy answer.
--
-- Takes the SET in one call, and must: rules 702.26g and 702.26h ask whether a
-- permanent's host is leaving in this same event, so a per-victim call could not
-- tell an Equipment whose creature is also going from one whose creature is
-- staying.
--
-- Records a PermanentAction.PhaseOut for everything in `leaving`, indirect
-- riders included (CR 702.26g phases them out too), as one event group, and
-- files the board before it (CR 603.10b).
--
-- `ending` is CR 610.4's "until": Nothing puts the direct rows on CR 702.26a's
-- untap-step schedule, Just an ending on PhasedOut.Until's. The indirect rows
-- are CR 702.26g's either way, riding back with their host. `phasesIn` is the
-- status an Until row's permanent takes as it phases in, so it rides only on
-- the direct rows of an ending.
phaseOutSet :: PlayerId.PlayerId -> Maybe ReturnEnding.ReturnEnding -> Maybe TapState.TapState -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
phaseOutSet fallback ending phasesIn hosts gs =
  let -- CR 101.2: a permanent an effect says can't phase out stays, whichever
      -- road asked, and so does whatever rides on it (CR 702.26g). A rider that
      -- can't is left behind by its host, for CR 704.5m/704.5n to settle.
      leaving = draggedAlong (stuck (draggedAlong Set.empty hosts gs) gs) hosts gs
      -- CR 702.26h: an object that would phase out both ways just phases out
      -- indirectly, which is exactly "its host is leaving too" -- so this is
      -- the rule and not a tie-break invented for it. It is also CR 702.26g for
      -- everything the closure added, the two rules being one expression here.
      -- Rule 702.26h's own half -- an object named by the effect AND dragged in
      -- the same event -- is what makes the host test come FIRST rather than
      -- second, and Parun.PhasingSpec's "CR 702.26h an object named AND dragged
      -- phases out indirectly" is the case that proves it, Clever Concealment
      -- naming a creature and its own Equipment in one announcement.
      status oid
        | maybe False (\x -> Set.member x leaving) (Game.hostOf oid gs) = PhasedOut.Indirectly (heldBy fallback oid gs)
        -- CR 702.26a schedules the return by who controlled the permanent when it
        -- phased out, which is not necessarily who asked: Reality Ripple aimed at
        -- an opponent's creature phases it back in at THAT player's untap step.
        -- For the turn-based action the two coincide, phasingOut having filtered
        -- on control.
        | otherwise = maybe PhasedOut.Directly (\e under -> PhasedOut.Until under (Just e) phasesIn) ending (heldBy fallback oid gs)
      gone = Foldable.foldr (\oid -> phaseOut (status oid) oid) gs (Set.toAscList leaving)
   in if Set.null leaving
        then gs
        else Event.simultaneouslyPure (recordActs PermanentAction.PhaseOut (Set.toAscList leaving) . Event.fileBoardBefore gs) gone

-- CR 603.2: one GameEvent.PermanentActed per permanent, in ascending order,
-- each against the board as it stands once every write is made.
recordActs :: PermanentAction.PermanentAction -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
recordActs action oids gs = Foldable.foldl' (\g oid -> Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed action oid Nothing Nothing [])) g) gs oids

-- CR 702.26a's first half: the phased-in permanents with phasing this player
-- controls.
--
-- The PROJECTED keywords, never the printed ones, for the reason
-- Parun.Engine.Speed.startingEngines gives -- an effect may grant phasing, and CR
-- 613.1f's Humility takes it away. CR 702.26p makes multiple instances
-- redundant, which is why membership answers this rather than the count the
-- projection carries.
--
-- Ascending, so the writes are deterministic. One gather and one grant walk
-- serve every permanent asked.
phasingOut :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
phasingOut pid gs =
  let projected = Projection.projectFrom (Projection.gather gs)
      grants = Projection.controlGrants gs
      mine oid =
        Map.member Keyword.Phasing (PC.keywords (projected oid gs))
          && Projection.controllerOfGiven grants oid gs == Just pid
   in filter mine (Set.toAscList (GameState.battlefield gs))

-- CR 702.26g: `hosts`, plus every Aura or Equipment attached to one of them,
-- plus every Aura or Equipment attached to one of THOSE, and so on.
--
-- The closure is the rule taken at its word twice over: an Aura enchanting an
-- Aura that enchants a phasing creature is attached to a permanent that phases
-- out, so it phases out too. No board in the pool builds that chain; the
-- fixpoint costs one extra pass on the ones that do not.
--
-- Guarded on the PROJECTED subtypes, because rule 702.26g names Auras,
-- Equipment and Fortifications rather than "whatever is attached". Anything
-- else that is somehow attached is illegal by CR 704.5p and stays behind for
-- Parun.Engine.Sba to detach.
--
-- `staying` is what can't phase out: never a host, never a rider, and what rides
-- on it stays with it.
draggedAlong :: Set.Set ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
draggedAlong staying hosts gs =
  let attachments = Set.filter (isAttachment gs) (GameState.battlefield gs)
   in closeOver (Set.difference attachments staying) (Set.difference hosts staying) gs

-- CR 101.2: which of `oids` an effect in force says can't phase out, the one
-- reader both phase-out roads ask, as `held` is for phasing in.
stuck :: Set.Set ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
stuck oids = RestrictedCreatures.prohibited (Prohibition.Phase PhaseDirection.Out) (Set.toList oids)

-- The transitive closure of `hosts` under "is attached to", taking riders only
-- from `candidates`. Shared by both halves of rule 702.26g -- the phase-out
-- draws its candidates from the battlefield, the phase-in from the indirect
-- rows -- so the two cannot disagree about what hangs off a permanent.
closeOver :: Set.Set ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
closeOver candidates hosts gs =
  let riders =
        Set.filter
          (\oid -> maybe False (\x -> Set.member x hosts) (Game.hostOf oid gs))
          (Set.difference candidates hosts)
   in if Set.null riders then hosts else closeOver candidates (Set.union hosts riders) gs

isAttachment :: GameState.GameState -> ObjectId.ObjectId -> Bool
isAttachment gs oid =
  let subtypes = Projection.subtypesOf oid gs
   in Set.member Subtype.Aura subtypes
        || Set.member Subtype.Equipment subtypes
        || Set.member Subtype.Fortification subtypes

-- Who controls `oid` right now, for the row about to be written. Live, because
-- the object is still on the battlefield at this moment -- CR 702.26e only takes
-- the answer away once it is gone, which is why the row stores it at all. The
-- fallback is unreachable for the same reason; `pid` is the nearest right
-- answer, being the player whose phasing event this is.
heldBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PlayerId.PlayerId
heldBy pid oid gs = Maybe.fromMaybe pid (Projection.controllerOf oid gs)

-- CR 702.26a's second half: the phased-out permanents that phased out under this
-- player's control, plus -- CR 702.26g -- the ones that phased out indirectly
-- while attached to them.
--
-- Reads the stored player and not Parun.Engine.Projection.View.controllerOf, because
-- rule 702.26a asks who controlled the permanent WHEN IT PHASED OUT, and CR
-- 702.26e has taken the live answer away in the meantime -- a phased-out
-- permanent is not in the set of objects a continuous effect affects.
--
-- Only the DIRECT rows are on rule 702.26a's schedule. An indirect row's stored
-- player is not a schedule at all (CR 702.26g: it "won't phase in by itself"),
-- so it rides back on the closure instead -- which is why an Aura one player
-- controls comes back with an opponent's creature and at that opponent's untap
-- step, not at its own controller's.
--
-- No keyword test on either side. A permanent that phased out because an effect
-- said so has no phasing ability, and CR 702.26a still phases it back in; the
-- keyword decides who LEAVES, never who returns.
--
-- The orphaned rows join the direct ones WHOEVER'S untap step this is, which is
-- CR 702.26n's own schedule: the turn their player would have begun did not
-- (CR 800.4k), so the rule names the next untap step there is rather than one
-- belonging to anybody. They are unioned into `onSchedule` before the closure
-- rather than beside it, so an Aura that phased out indirectly on an orphaned
-- host still rides back with that host (CR 702.26g).
--
-- A permanent an effect holds (CR 101.2, `held`) drops off `onSchedule`, and
-- what rides on it stays with it (CR 702.26g). It is only passed over: its row
-- stands, so the first untap step on its schedule after the hold ends takes it.
-- Scenarios teferi-timeless-voyager-held-creatures-miss-their-untap-step and
-- the-city-on-the-edge-of-forever-keeps-every-artifact-and-creature-phased-out-until-its-token
-- are the proofs, stored and printed, and "CR 702.26n a held orphaned row waits out the hold" in
-- Parun.PhasingSpec the orphaned half.
phasingIn :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
phasingIn pid gs = returningOf (Map.keysSet (Map.filter (\row -> row == PhasedOut.Directly pid || isOrphaned row) (GameState.phasedOut gs))) gs

-- What phases in when `due` is asked to: `due` less what an effect holds (CR
-- 101.2, `held`), plus -- CR 702.26g -- what rides on the rest. Ascending.
returningOf :: Set.Set ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
returningOf due gs =
  let onSchedule = Set.difference due (held (Set.toList due) gs)
      indirect = Map.keysSet (Map.filter isIndirect (GameState.phasedOut gs))
   in Set.toAscList (closeOver indirect onSchedule gs)

-- | The phased-out permanents an effect naming phased-out permanents reaches
-- (CR 702.26b's "except"), Time and Tide's "all phased-out creatures": every
-- row `matches` admits but an indirect one, which CR 702.26g says "won't phase
-- in by itself". data/scenarios/phasing/time-and-tide-leaves-an-indirectly-phased-out-equipment-out-with-its-held-creature.json
-- proves the exclusion.
phasedOutMatching :: (ObjectId.ObjectId -> Bool) -> GameState.GameState -> Set.Set ObjectId.ObjectId
phasedOutMatching matches gs = Set.filter matches (Map.keysSet (Map.filter (not . isIndirect) (GameState.phasedOut gs)))

-- CR 101.2 / 702.26c: which of `due` an effect in force says can't phase in --
-- a resolution's stored row (Prohibition.Phase In, Teferi, Timeless Voyager's
-- -8) or a printed static (RestrictedAction.PhaseIn, The City on the Edge of
-- Forever's Human token). The one reader every phase-in road asks.
held :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
held due gs = Set.union (RestrictedCreatures.prohibited (Prohibition.Phase PhaseDirection.In) due gs) (ObjectRestriction.restricted RestrictedAction.PhaseIn due gs)

isIndirect :: PhasedOut.PhasedOut -> Bool
isIndirect status = case status of
  PhasedOut.Directly _ -> False
  PhasedOut.Indirectly _ -> True
  -- CR 702.26n reschedules a DIRECT row and changes nothing else about it.
  PhasedOut.Orphaned _ -> False
  PhasedOut.Until {} -> False

-- CR 610.4a: an Until row is off the untap step's schedule, so it is never
-- orphaned either -- CR 702.26n reschedules rule 702.26a's.
isOrphaned :: PhasedOut.PhasedOut -> Bool
isOrphaned status = case status of
  PhasedOut.Directly _ -> False
  PhasedOut.Indirectly _ -> False
  PhasedOut.Orphaned _ -> True
  PhasedOut.Until {} -> False

-- | CR 610.4: the second one-shot effect, for every Until row whose stated
-- event has happened -- each permanent phases in, and CR 702.26g's indirect
-- riders with it. Run beside Parun.Engine.MoveDuration.returnDue, rule 610.3's
-- twin, after every action of a resolution, after each part of a cost paid
-- outside one and at every settle, and like it no
-- triggered ability. Austere Command's scenario
-- cr-610-4-austere-command-destroys-the-creature-its-first-mode-phased-in-from-oubliette
-- proves the first.
--
-- CR 610.4d: the phase-ins created after one event are one event, so they are
-- batched by the event group their ending happened in
-- (Parun.Engine.MoveDuration.dueIn), earlier groups first.
--
-- CR 603.4: the board each event left is filed before its phase-ins,
-- returnDue's reason. data/scenarios/trigger's Planar Cleansing scenario proves
-- it.
--
-- A permanent an effect holds (CR 101.2, `held`) does not phase in, and its
-- row's ending is spent, since rule 610.4 creates the second one-shot effect
-- once: it stays phased out until some other effect phases it in (CR 610.4a).
-- What rides on it stays with it. Scenario
-- the-city-on-the-edge-of-forever-s-token-keeps-an-oubliette-d-creature-out-as-oubliette-leaves
-- is the proof for a printed hold.
phaseInDue :: GameState.GameState -> (Bool, GameState.GameState)
phaseInDue gs =
  let rows = GameState.phasedOut gs
      batches =
        Map.fromListWith
          (flip (<>))
          ( do
              (oid, PhasedOut.Until _ (Just ending) _) <- Map.toList rows
              Just group <- [MoveDuration.dueIn ending gs]
              pure (maybe (Right ()) Left group, [oid])
          )
      indirect = Map.keysSet (Map.filter isIndirect rows)
      spent row = case row of
        PhasedOut.Until under _ _ -> PhasedOut.Until under Nothing Nothing
        _ -> row
      spend g oid = g {GameState.phasedOut = Map.adjust spent oid (GameState.phasedOut g)}
      batch g due =
        let holding = held due g
            returning = Set.toAscList (closeOver indirect (Set.difference (Set.fromList due) holding) g)
            heldSpent = Foldable.foldl' spend g (Set.toList holding)
            phased
              | Foldable.null returning = heldSpent
              | otherwise = Event.simultaneouslyPure (\g' -> recordActs PermanentAction.PhaseIn returning (Foldable.foldr phaseIn (Foldable.foldr phasesInAs g' returning) returning)) heldSpent
         in Foldable.foldr Prepare.mintOnPhasedIn phased returning
   in if Map.null batches then (False, gs) else (True, Foldable.foldl' (batch . Trigger.fileBoards) gs (Map.elems batches))

-- Oubliette's "tap that creature as it phases in this way": the status an Until
-- row names, written before the phase-in and as no tap or untap event, so
-- nothing triggers on its becoming tapped (Oubliette's 2020-08-07 ruling). An
-- indirect rider (CR 702.26g) names none. So a permanent an effect says can't
-- become tapped (Event.tapPermitted) phases in tapped all the same:
-- docs/decisions/whether-a-permanent-that-cant-become-tapped-phases-in-tapped-from-oubliette.md.
phasesInAs :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
phasesInAs oid gs = case phasedOutStatus oid gs of
  Just (PhasedOut.Until _ _ (Just status)) -> gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = status}) oid (GameState.objects gs)}
  _ -> gs

-- | CR 702.26n's second sentence, at the moment CR 800.4k decides `pid`'s turn
-- does not begin: every row on rule 702.26a's schedule for a player who has left
-- is moved onto rule 702.26n's, and phases in at the next untap step that runs.
--
-- Called from Parun.Engine.Engine's two CR 800.4k branches -- the seat walk and a
-- departed player's spent extra turn -- which is where "would have begun" is
-- decided, and is why this function does not test whether `pid` has left: its
-- callers are already on the branch that answered that.
--
-- The INDIRECT rows are left alone, and rule 702.26g is why: such a row is not a
-- schedule at all, so there is nothing to reschedule -- it rides back with its
-- host, whose own row this function moves if that host is orphaned too.
orphanSchedule :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
orphanSchedule pid gs =
  let reschedule row = if row == PhasedOut.Directly pid then PhasedOut.Orphaned pid else row
   in gs {GameState.phasedOut = Map.map reschedule (GameState.phasedOut gs)}

-- CR 702.26b: status becomes "phased out", and -- the rule's own last sentence,
-- restating CR 506.4 -- the permanent is removed from combat.
--
-- Game.removeFromCombat is CR 506.4's one performer, so a creature that phases
-- out mid-combat stops being an attacking, blocking, blocked or unblocked
-- creature exactly as one that left the battlefield would. It is called even
-- outside combat, where it is a no-op on an id the record does not name.
--
-- Object.attachedTo is NOT cleared, which is CR 702.26i and CR 702.26g's
-- "phases in along with the permanent it's attached to" at once: the attachment
-- has to survive the trip for either sentence to be answerable when the
-- permanent comes back. Nothing else clears it meanwhile -- see the module
-- comment.
--
-- Object.paired IS, since CR 702.95a's pairing lasts only while both creatures
-- are on the battlefield (CR 702.26f). The creature left behind is
-- Soulbond.endWhenBroken's. data/scenarios/phasing's cr-702-95a-* scenarios
-- prove it.
phaseOut :: PhasedOut.PhasedOut -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
phaseOut status oid gs =
  Game.removeFromCombat
    oid
    gs
      { GameState.objects = Soulbond.unpair oid (GameState.objects gs),
        GameState.battlefield = Set.delete oid (GameState.battlefield gs),
        GameState.phasedOut = Map.insert oid status (GameState.phasedOut gs)
      }

-- CR 702.26c: status becomes "phased in", and "the game once again treats it as
-- though it exists".
--
-- No combat counterpart to phaseOut's removal: CR 506.4 has no clause putting
-- anything back, and the untap step is not a combat phase.
--
-- CR 702.26i is the one thing that comes back CHANGED: an attachment that phased
-- out DIRECTLY phases in attached only if what it was attached to is still there,
-- and unattached otherwise. See hostRemains.
--
-- No GameEvent.BecameUnattached for that write, which is CR 702.26j: abilities
-- that trigger on a permanent becoming attached or unattached do not trigger on
-- its phasing in or out. Parun.PhasingSpec holds the fence, beside the one that
-- keeps GameEvent.BecameAttached out of the same function.
phaseIn :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
phaseIn oid gs =
  let -- CR 702.26i names only the DIRECT rows, and the restriction is the rule's
      -- and not a shortcut: an indirect row (CR 702.26g) comes back on its host's
      -- own schedule, in the same event as that host, so asking whether the host
      -- is still there would be asking about a board mid-write.
      unattaching = case phasedOutStatus oid gs of
        Just (PhasedOut.Directly _) -> not (hostRemains oid gs)
        Just (PhasedOut.Indirectly _) -> False
        -- An orphaned row IS a direct row (CR 702.26n reschedules it and
        -- nothing more), so rule 702.26i names it and it takes the same test.
        Just (PhasedOut.Orphaned _) -> not (hostRemains oid gs)
        -- CR 610.4's phase-in is a direct row's too: rule 702.26i names any
        -- attachment that phased out directly.
        Just PhasedOut.Until {} -> not (hostRemains oid gs)
        Nothing -> False
      -- CR 702.103g: a bestowed Aura that phases in unattached ceases to be
      -- bestowed.
      detach o = o {Object.attachedTo = Nothing, Object.bestowed = False}
   in gs
        { GameState.battlefield = Set.insert oid (GameState.battlefield gs),
          GameState.phasedOut = Map.delete oid (GameState.phasedOut gs),
          GameState.objects =
            if unattaching
              then Map.adjust detach oid (GameState.objects gs)
              else GameState.objects gs
        }

-- CR 702.26i's condition: is the object or player this permanent was attached to
-- when it phased out still there for it to phase in attached to?
--
-- Not guarded on the permanent being an Aura, Equipment or Fortification, the way
-- draggedAlong's outward trip is. Rule 702.26i names those three, and CR 704.5p
-- makes anything ELSE that is somehow attached illegal -- so detaching it is the
-- same answer rule 704.5p would reach, and asking Parun.Engine.Projection for the
-- subtypes of a permanent that is not on the battlefield yet cannot answer at all.
--
-- "Still in the same zone" is read off Object.zone rather than off
-- GameState.battlefield membership, and the difference is a rule: CR 702.26d makes
-- phasing not a zone change, so a host that has ALSO phased out is still in the
-- battlefield zone and its Equipment comes back attached to it. A host that truly
-- left is gone from GameState.objects entirely (CR 400.7 mints a new object for
-- the destination), which is the Nothing this reads as "not there".
--
-- Attached to nothing at all answers True: rule 702.26i has nothing to say about
-- it, and there is no attachment to lose.
--
-- The PLAYER arm is rule 702.26i's "or that player is still in the game", and
-- Clever Concealment is what reaches it: a permanent attached to a player is an
-- Aura (CR 702.5d), which Reality Ripple's artifact, creature or land cannot
-- name but which "any number of target nonland permanents you control" does.
-- The scenario phasing/cr-702-26i-an-aura-attached-to-a-player-phases-in-still-attached
-- is the case.
hostRemains :: ObjectId.ObjectId -> GameState.GameState -> Bool
hostRemains oid gs = case Game.lookupObject oid gs >>= Object.attachedTo of
  Nothing -> True
  Just recipient -> case Recipient.playerOf recipient of
    -- "or that player is still in the game" -- the roster Game.stillPlaying
    -- answers, which CR 800.4 empties as players leave.
    Just pid -> Foldable.elem pid (Game.stillPlaying gs)
    Nothing ->
      maybe
        False
        ((== Zone.Battlefield) . Object.zone)
        (Recipient.objectOf recipient >>= flip Game.lookupObject gs)

-- | CR 702.26b's membership test, for the rules that are on the far side of its
-- "except for rules and effects that specifically mention phased-out
-- permanents". A reader that walks GameState.battlefield already has rule
-- 702.26b's answer; one holding an id it did not read off the battlefield, as
-- CR 702.26e's resolution-time freeze does, needs this.
isPhasedOut :: ObjectId.ObjectId -> GameState.GameState -> Bool
isPhasedOut oid gs = Map.member oid (GameState.phasedOut gs)

-- | CR 702.26b over a binding no target check re-reads (a reserved slot's): what
-- it names, less a phased-out permanent. Parun.Types.Recipient's players stay.
-- The scenarios tetravus-phased-out-in-response-makes-no-tokens and
-- fishing-pole-phased-out-in-response-keeps-its-bait prove it.
existing :: GameState.GameState -> Set.Set Recipient.Recipient -> Set.Set Recipient.Recipient
existing gs = Set.filter (maybe True (not . (\x -> isPhasedOut x gs)) . Recipient.objectOf)

-- | The whole CR 702.26b row: who controlled the permanent when it phased out,
-- and which of rule 702.26's two schedules it is on. Nothing if it is not phased
-- out. Exposed for specs.
phasedOutStatus :: ObjectId.ObjectId -> GameState.GameState -> Maybe PhasedOut.PhasedOut
phasedOutStatus oid gs = Map.lookup oid (GameState.phasedOut gs)

-- | Who controlled a phased-out permanent when it phased out, or Nothing if it
-- is not phased out. CR 702.26a's comparand, exposed for specs.
phasedOutUnder :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
phasedOutUnder oid gs = fmap storedPlayer (phasedOutStatus oid gs)

-- | The player a row stores: who controlled the permanent when it phased out
-- (CR 702.26a), whichever schedule the row is on.
storedPlayer :: PhasedOut.PhasedOut -> PlayerId.PlayerId
storedPlayer row = case row of
  PhasedOut.Directly pid -> pid
  PhasedOut.Indirectly pid -> pid
  PhasedOut.Orphaned pid -> pid
  PhasedOut.Until pid _ _ -> pid
