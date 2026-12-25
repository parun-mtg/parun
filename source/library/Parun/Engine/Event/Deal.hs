{-# LANGUAGE Safe #-}

-- Settling dealt damage through the CR 616.1 loop (CR 615), thread by thread.
module Parun.Engine.Event.Deal where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Event.Damage as Damage
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Step as Step
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prevention as Prevention
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects

-- The same loop, answering CR 615.13's second question as well: WHICH prevention
-- effects applied on the way, and how much each of them prevented.
--
-- A separate entry rather than a wider applyReplacementsIn because only the
-- damage class can answer anything but the empty list -- CR 615.1 makes a
-- prevention effect a thing that watches a DAMAGE event -- so every other caller
-- would be threading a value it knows is empty.
--
-- The survivors are a LIST for the same class's other reason: CR 614.9's
-- counted redirection (Harm's Way) moves part of an event and leaves the rest
-- where it was, so one proposed damage event can come out of the loop as two.
-- Every other class comes out as at most one, which applyReplacementsIn reads
-- off the first component alone. Each survivor carries what applied to it (CR
-- 614.5), for a countdown left unspent to meet it afterwards (`reopened`).
--
-- `earlier` is what the batch has already prevented and let through, and the
-- answer extends it: CR 702.64b's ceiling and CR 615.10's floor span one
-- source's damage to one recipient across the batch (Replacement.Tally).
applyReplacementsReporting :: Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> ProposedEvent.ProposedEvent -> Game.Type.Game ([Replacement.DamageThread], [Replacement.DamageThread], Replacement.Tally)
applyReplacementsReporting asOf batch allowances spent earlier event = do
  (outcome, residue, prevented, _, _, _, _, applied) <- Core.loop Settle.none asOf batch Nothing allowances spent earlier Nothing Nothing [] Map.empty event
  let (added, dealt) = Either.partitionEithers residue
  pure (fmap (\de -> (de, applied)) (Maybe.maybeToList (outcome >>= Replacement.asDamageEvent)) <> dealt, added, prevented)

-- CR 615: settle one proposed damage event. Empty means it does not happen; two
-- or more is CR 614.9's counted redirection having moved part of it (Harm's
-- Way). The second answer is what comes back unsettled (`DamageThread`), and the
-- third `earlier`, the batch's tally so far (Replacement.Tally), extended by
-- what each prevention effect applying to THIS event prevented or let through.
resolveDamage :: Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> DamageEvent.DamageEvent -> Game.Type.Game ([Replacement.DamageThread], [Replacement.DamageThread], Replacement.Tally)
resolveDamage allowances spent earlier de =
  applyReplacementsReporting Nothing Set.empty allowances spent earlier (ProposedEvent.WouldDealDamage de)

-- CR 608.2f / 510.2: settle a whole batch of SIMULTANEOUS damage events, and
-- answer the survivors. The typed door Parun.Engine.Damage uses, so Damage never
-- cases on a ProposedEvent or on a ReplacementEffect.
--
-- Replacement.oneEventPerRecipient joins what landed on one recipient: a
-- redirect moving one proposal of a source onto a recipient another proposal of
-- it is already damaging, which
-- docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md
-- makes one event. A split that moved nothing is rejoined earlier, in
-- chooseAndApply. Run over the whole batch because a half can come back as a
-- DamageThread; the key's source component keeps a CR 510.2 batch's separate
-- dealers apart. Halves that come back together are joined earlier, in
-- settleThreads.
--
-- Each event still runs its OWN CR 616.1 loop and the loop's unit is still one
-- event, which is what CR 614.5 and CR 615.10 both describe. Five things this
-- adds over calling resolveDamage per event, and all five are rules the BATCH is
-- the only place to state:
--
--   * CR 616.1's APNAP clause, because a lone event has one affected object and
--     so one chooser: only a batch can present choices to two players at once.
--     orderBatch walks the batch in that order, each seat's questions asked in
--     its turn.
--   * CR 615.7's ALLOCATION, because the shield is a single resource divided
--     across the whole batch and the rule gives that choice to the shielded side.
--     orderBatch asks it and hands back each event's share of every countdown.
--   * CR 615.13's GROUPING, because that rule fires an ability "each time a
--     prevention effect is applied to one or more simultaneous damage events",
--     so one instance reaching three of this batch's events is ONE prevention of
--     the total rather than three.
--   * CR 615.8's INSTANCE, because "the next time a specific source would
--     deal damage" is every event that source deals at that time (CR 510.2),
--     so a one-use prevention row is spent once the batch is settled rather
--     than by its first event (Replacement.spendPrevented). A shield counter
--     comes off then too, one per batch (Replacement.shieldsApplied).
--   * CR 700.1's EVENT, because "if damage would be dealt" looks for everything
--     dealt at once, so what a row runs in the damage's place is queued for the
--     batch and not for each event (Replacement.joinInsteads).
resolveDamageBatch :: [DamageEvent.DamageEvent] -> Game.Type.Game ([DamageEvent.DamageEvent], [Prevention.Prevention])
resolveDamageBatch events = do
  before <- State.get
  (dealt, (prevented, _, insteads)) <- settleThreads Nothing mempty [] (fmap (\de -> (de, Set.empty)) events)
  State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingReplacementEffects = StoredEffects.pendingReplacementEffects (GameState.stored gs) <> Seq.fromList (Replacement.joinInsteads insteads)}})
  Replacement.spendPrevented prevented
  Foldable.for_ (Replacement.shieldsApplied prevented) $ \oid -> do
    gs <- State.get
    Counters.removeCounters (Projection.controllerOf oid gs) oid CounterKind.Shield 1
  after <- State.get
  pure (Replacement.oneEventPerRecipient (fmap (Damage.asThough (Game.eventBoard after) . Damage.asDealt before after) dealt), Replacement.groupPreventions prevented)

-- CR 615.7: a row owes its division over damage an Eye for an Eye adds as much
-- as over what was proposed, so a batch holding a thread such a row reaches
-- settles what `settlesFirst` admits, asking only what touches it, and the rest
-- wait for what that adds.
--
-- `earlier` is the batch's tally so far, threaded through each thread in turn
-- and answered extended (applyReplacementsReporting).
--
-- What waits is joined per recipient first (Replacement.oneThreadPerRecipient):
-- two redirects landing parts of one source's damage on one recipient make one
-- event there, so Pyromancer's Gauntlet adds 2 to it once (CR 614.5). Proved by
-- the scenario harms-way-twice-onto-one-recipient-takes-pyromancers-gauntlet-once.
--
-- CR 805.6: the active team's players make their choices in whatever order
-- they like, so the first round in which that order changes what settlesFirst
-- admits (teamOrderMatters) asks the team for it (inActiveTeamOrder), and
-- `named` carries the answer through every later round. Seat order before
-- then, where no order is observable. The team scenarios
-- cr-805-6-the-active-team-names-which-teammate-s-damage-choice-comes-first
-- and its control prove it.
--
-- `done` is the damage earlier rounds settled. Once nothing waits, what of it a
-- countdown still has points for settles again (`reopened`).
settleThreads :: Maybe [PlayerId.PlayerId] -> Replacement.Tally -> [Replacement.DamageThread] -> [Replacement.DamageThread] -> Game.Type.Game ([DamageEvent.DamageEvent], Replacement.Tally)
settleThreads named earlier done threads = do
  gs0 <- State.gets Game.eventBoard
  chosen <- case named of
    Just order -> pure (Just order)
    Nothing
      | Damage.teamOrderMatters earlier gs0 threads (Turn.activePlayers gs0) ->
          Just <$> Record.inActiveTeamOrder (\now team -> Damage.teamOrderMatters earlier now threads team) (filter (\x -> Foldable.elem x (Game.stillPlaying gs0)) (Game.apnapOrder gs0)) (\pid order -> pure (order <> [pid])) []
      | otherwise -> pure Nothing
  gs <- State.gets Game.eventBoard
  let order = Maybe.fromMaybe (Game.apnapOrder gs) chosen
      first = Damage.settlesFirst order earlier gs threads
      step (dealt0, added0, prevented0) ((de, spent), allowance) = do
        (survivors, added, prevented1) <- resolveDamage allowance spent prevented0 de
        pure (dealt0 <> survivors, added0 <> added, prevented1)
  ((dealt, added, prevented), later) <- Replacement.orderBatch order earlier first (Damage.settlingSeat order earlier gs threads) step ([], [], earlier) threads
  settled <- State.gets Game.eventBoard
  let waiting = Replacement.oneThreadPerRecipient (Damage.declinable prevented settled) (added <> later)
      allDone = done <> dealt
      (closed, open) = Either.partitionEithers (reopened prevented settled allDone)
  if Foldable.null waiting
    then
      if Foldable.null open
        then pure (fmap fst allDone, prevented)
        else settleThreads chosen prevented closed open
    else settleThreads chosen prevented allDone waiting

-- CR 615.7 / 616.1f: settled damage, on the Right where a countdown a division
-- kept from it, or gave only part of it, still has points, another row having
-- taken the damage its share was for; that row can apply again, so a shield is
-- never left unspent while damage it covers is dealt. A prevention is taken off
-- what has applied, since it prevents each 1 damage until it is at 0, but
-- not from damage that can't be prevented, which it meets once (CR 615.12a). A
-- redirect stays spent on what it moved (CR 614.5).
--
-- Each round spends a countdown or ends one row's chance at an event, so this
-- terminates. Proved by the scenarios
-- a-shield-circle-of-protection-red-left-unspent-stops-the-other-giant,
-- a-shield-left-unspent-meets-the-rest-of-the-hit-eye-for-an-eye-answered,
-- cover-of-winter-left-unspent-on-you-stops-more-of-your-blockers-damage,
-- harms-way-left-unspent-on-a-player-redirects-a-creatures-damage and
-- a-second-shields-surplus-meets-damage-furnace-of-rath-adds.
reopened :: Replacement.Tally -> GameState.GameState -> [Replacement.DamageThread] -> [Either Replacement.DamageThread Replacement.DamageThread]
reopened tally gs threads =
  let -- One walk of the board's rows for every thread; see #11568.
      affecting = Projection.replacementsAffecting gs
      viewOf = Projection.viewsOf gs
      owed (de, spent) =
        let offered = snd (Step.freshCandidates affecting Nothing gs Set.empty Map.empty Set.empty tally Map.empty (ProposedEvent.WouldDealDamage de))
            meets candidate =
              Set.notMember (ReplacementCandidate.identity candidate) spent
                || (Foldable.any Replacement.prevents (Replacement.damageRewriteOf candidate) && Replacement.preventable viewOf gs de)
         in Set.fromList (fmap ReplacementCandidate.identity (filter (\candidate -> Replacement.hasCountdown gs candidate && meets candidate) offered))
      reopen thread@(de, spent) =
        let rows = owed thread
         in if Set.null rows then Left thread else Right (de, Set.difference spent rows)
   in fmap reopen threads
