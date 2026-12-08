{-# LANGUAGE Safe #-}

-- The destroy funnel (CR 701.8) and its CR 614.8 regeneration shields.
module Parun.Engine.Event.Destruction where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Damage as Damage
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.ReplacedDestruction as ReplacedDestruction
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Zone as Zone

-- CR 701.8 / 614.8: settle a proposed destruction. `Just` is the object actually
-- destroyed -- which need not be the one asked about, since a rewrite may
-- redirect it; `Nothing` means a replacement took the event (regeneration), and
-- that rewrite has already done its own work.
--
-- `asOf` is applyReplacementsIn's, and the destroy funnel always supplies it: CR
-- 608.2f gives even a single Doom Blade a one-element batch, and when that batch
-- is itself part of a CR 704.3 pass the board is the pass's rather than the
-- batch's (Event.destroyInBatch).
resolveDestruction :: Maybe GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> ObjectId.ObjectId -> Game.Type.Game (Maybe ObjectId.ObjectId)
resolveDestruction asOf cause regenerability oid = do
  live <- State.get
  let settledRegenerability = Damage.strengthen (Maybe.fromMaybe live asOf) oid regenerability
  outcome <- Core.applyReplacementsIn Settle.none asOf Set.empty Set.empty (ProposedEvent.WouldBeDestroyed oid settledRegenerability cause)
  pure (outcome >>= Replacement.asDestruction)

-- The single destruction funnel (CR 701.8 / 702.12b): the Destroy opcode and the
-- CR 704.5g/h state-based actions both flow through here.
--
-- Takes the WHOLE BATCH rather than one permanent at a time, because CR 608.2f
-- and CR 704.3 make the batch one simultaneous event. A lone destruction is the
-- one-element batch.
--
-- CR 702.12b's indestructible gate is judged for every member against the state
-- the batch began in, BEFORE any of them moves -- which is why this takes a list.
-- A permanent granting the others indestructible is still on the battlefield at
-- that moment even when it is itself in the batch, so it dies alone. Judging each
-- member against a board its predecessors had left would make the answer depend on
-- an order CR 608.2f gives nobody the right to decide.
--
-- The gate also precedes the replacement loop, per CR 614.7: an event that never
-- happens neither applies nor consumes a regeneration shield. Otherwise the
-- would-be-destroyed event is offered to CR 616.1, and a survivor goes to its
-- owner's graveyard via changeZone. CR 701.19c is Replacement.admits, asked in
-- that loop.
--
-- The door for a batch that is a whole event whose caller does not care what died;
-- destroyReturning is the same door for a caller that does, destroyInBatch for a
-- batch nested in a larger event, and destroyIn is the shared body.
--
-- This door and destroyReturning are the EFFECT's, which is why neither takes a
-- Parun.Types.DestructionCause: a caller with a whole event of its own to destroy in
-- is a resolving spell or ability (CR 609.1), and CR 122.1c's shield reads that.
-- The rules' own destructions come through destroyInBatch, which asks. The one
-- exception is a destruction among what replaced another (asPartOf): it is part
-- of that event, so it takes that event's board and cause (Hyena Umbra's ruling
-- has the game rules destroy the Aura in place of a lethal-damage destruction).
destroy :: Settle.Settle -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game ()
destroy settle regenerability oids = Monad.void (destroyReturning settle regenerability oids)

-- destroy, answering with the permanents it ACTUALLY destroyed (CR 701.8b), which
-- is emphatically not the batch it was handed: an indestructible member never
-- reaches the destruction event (CR 702.12b) and a regenerated one has it replaced
-- (CR 701.8c), so neither is in this answer.
--
-- Each surviving destruction reports the SETTLED object rather than the one asked
-- about, for the reason the graveyard move follows it -- a CR 616.1 rewrite may
-- redirect the destruction. Nothing in the pool does, so the lists are equal today.
--
-- PAIRED with the CR 400.7 incarnation the graveyard move minted, which is a
-- different object from the one destroyed and the only one a later clause can
-- name: "put into a graveyard this way" is a card in a graveyard, and the
-- permanent that was destroyed no longer exists. Nothing for a move the CR 616.1
-- loop cancelled, and the id alone says nothing about WHERE it landed -- a CR
-- 614 replacement may have sent it to exile instead (Rest in Peace), which is
-- why the reader asks the board rather than trusting this answer's presence.
--
-- A second door rather than a return type on `destroy`, the changeZoneReturning
-- posture: only the Destroy opcode's bound slots use the answer.
destroyReturning :: Settle.Settle -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
destroyReturning settle regenerability oids = do
  replaced <- State.gets (Snapshots.replacedDestruction . GameState.snapshots)
  destroyIn settle (ReplacedDestruction.board <$> replaced) (maybe DestructionCause.ByEffect ReplacedDestruction.cause replaced) regenerability oids

-- destroy for a batch that is one PART of a larger simultaneous event, whose board
-- is `asOf`. CR 704.3's state-based-action check is that event, and Sba is the
-- only caller: its put-into-graveyard and destruction batches are a sequence only
-- in the implementation, so both stand on the board the pass began in -- an
-- animated Rest in Peace the pass itself buries still exiles the card of the
-- creature the pass destroys.
--
-- A separate door rather than a parameter on `destroy`, for changeZoneInBatch's
-- reason: every other caller has no larger event to name.
--
-- The one door that ASKS for the Parun.Types.DestructionCause, because it is the one
-- whose caller may be a rule: CR 704.5g/h destroy with no effect involved, which is
-- what CR 122.1c's replacement does not reach.
destroyInBatch :: Settle.Settle -> GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game ()
destroyInBatch settle asOf cause regenerability oids = Monad.void (destroyIn settle (Just asOf) cause regenerability oids)

-- The shared body. Three readers of a board, and they do NOT all get the same one:
--
--   1. The CR 616.1 replacement loops -- the destruction's and the
--      put-into-graveyard that follows -- collect from `gs`, the containing
--      event's board. That is CR 608.2f / 704.3's "single event" reading: the
--      effects in force are the ones that existed before it, so an effect
--      belonging to a permanent the same event is removing still applies.
--   2. The CR 702.12b gate reads `gs` too. Indestructibility is a fact about the
--      permanent when the event's conditions were judged; letting an earlier part
--      of the same event change it would make the answer depend on an order CR
--      608.2f gives nobody the right to decide.
--   3. The existence filter reads `live`, NOT `gs`, per CR 614.7: an object an
--      earlier part of the event already put into a graveyard is not on the
--      battlefield to be destroyed, so no destruction event happens for it and no
--      regeneration shield may be offered one. The reachable shape is an Aura
--      named by CR 704.5m and CR 704.5g in the same pass.
--
-- CR 122.1c is the first DestructionR for which (1) is not vacuous: a shield
-- counter's replacement is minted from the permanent holding the counter
-- (Projection.shieldOf), so the destruction loop finds it on the FROZEN board rather
-- than on the live one. CR 701.19b's static regeneration (Mossbridge Troll) and
-- CR 702.89a's umbra armor read the same way: each row belongs to a permanent,
-- so the loop finds it on the frozen board too.
--
-- The whole body is ONE event, which is what `simultaneously` stamps on
-- everything it records: CR 608.2f makes an action taken on multiple objects
-- simultaneous, and every caller here hands a batch that one effect named. That
-- is the same sentence the three readings above already rest on -- a batch judged
-- against one board, not a sequence -- so the bracket adds no claim they do not.
-- Day of Judgment's deaths are the case it decides, and CR 603.10a's own Example
-- is why they must not be a sequence.
destroyIn :: Settle.Settle -> Maybe GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
destroyIn settle asOf cause regenerability oids = Record.simultaneously $ do
  live <- State.get
  let gs = Maybe.fromMaybe live asOf
      queue = StoredEffects.pendingReplacementEffects . GameState.stored
      setQueue q g = g {GameState.stored = (GameState.stored g) {StoredEffects.pendingReplacementEffects = q}}
  -- CR 614.6 / 608.2f: what replaced a member's destruction (Crackling
  -- Emergence's sacrifice) is part of this one event, so it runs inside the
  -- bracket, where CR 603.10a looks back to the board before the batch, and
  -- moves what it moves on `gs` (asPartOf). Only what this batch queued runs
  -- here; anything queued before waits for its own drain.
  before <- State.gets queue
  State.modify' (setQueue Seq.empty)
  destroyed <- fmap Maybe.catMaybes . Monad.forM (Caused.doomedAmong live gs oids) $ \oid -> do
    settled <- resolveDestruction (Just gs) cause regenerability oid
    case settled of
      -- CR 701.8c: a regeneration effect REPLACED the destruction, so nothing was
      -- destroyed here and this member is not in the answer.
      Nothing -> pure Nothing
      -- The graveyard move follows the SETTLED object, so a rewrite redirecting
      -- the destruction is honoured. changeZone is a no-op for an object already
      -- gone, which is what makes naming the batch's members up front safe.
      Just target -> do
        arrived <- destroying target (Core.changeZoneInBatchReturning settle gs target Zone.Graveyard)
        pure (Just (target, arrived))
  Caused.asPartOf gs cause (Settle.queued settle)
  State.modify' (\g -> setQueue (before <> queue g) g)
  pure destroyed

-- destroyIn's first half for a batch on `asOf`: each member's destruction
-- through its CR 616.1 loop, answering the settled objects whose destruction
-- stands -- a regeneration shield or umbra armor (CR 701.19a, 702.89a)
-- replaced the rest, which then move nowhere; what a replacement does instead
-- (umbra armor's destruction of its Aura) is queued, not run. The caller puts
-- the answer into graveyards and drains the queue itself: Parun.Engine.Sba
-- does both after Lich's Mirror's reset, which contests only what would really
-- move.
destructionsStanding :: GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
destructionsStanding asOf cause regenerability oids = do
  live <- State.get
  fmap Maybe.catMaybes (Monad.mapM (resolveDestruction (Just asOf) cause regenerability) (Caused.doomedAmong live asOf oids))

-- CR 701.8a: run `move`, the graveyard move of `oid`'s standing destruction,
-- under Scratch.destroying, which Moved.destroyed records. destroyIn and
-- Parun.Engine.Sba's CR 704.5g/h move are the two callers.
destroying :: ObjectId.ObjectId -> Game.Type.Game a -> Game.Type.Game a
destroying oid move = do
  let setDestroying x g = g {GameState.scratch = (GameState.scratch g) {Scratch.destroying = x}}
  saved <- State.gets (Scratch.destroying . GameState.scratch)
  State.modify' (setDestroying (Just oid))
  result <- move
  State.modify' (setDestroying saved)
  pure result
