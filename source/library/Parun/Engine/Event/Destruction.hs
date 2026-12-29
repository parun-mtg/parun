{-# LANGUAGE Safe #-}

-- The destroy funnel (CR 701.8) and its CR 614.8 regeneration shields.
module Parun.Engine.Event.Destruction where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Damage as Damage
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Zone as Zone

-- CR 701.8 / 614.8: settle a proposed destruction. `Just` is the object
-- actually destroyed, which a rewrite may have redirected; `Nothing` means a
-- replacement took the event (regeneration) and has already done its own work.
--
-- `asOf` is applyReplacementsIn's, always supplied by the destroy funnel: the
-- batch's board (CR 608.2f), or a CR 704.3 pass's where the batch is part of
-- one (Event.destroyInBatch).
resolveDestruction :: Maybe GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> ObjectId.ObjectId -> Game.Type.Game (Maybe ObjectId.ObjectId)
resolveDestruction asOf cause regenerability oid = do
  live <- State.get
  let settledRegenerability = Damage.strengthen (Maybe.fromMaybe live asOf) oid regenerability
  outcome <- Core.applyReplacementsIn Settle.none asOf Set.empty Set.empty (ProposedEvent.WouldBeDestroyed oid settledRegenerability cause)
  pure (outcome >>= Replacement.asDestruction)

-- The single destruction funnel (CR 701.8 / 702.12b), for the Destroy opcode
-- and the CR 704.5g/h state-based actions both.
--
-- Takes the WHOLE BATCH: CR 608.2f and CR 704.3 make it one simultaneous event,
-- so CR 702.12b's indestructible gate is judged for every member against the
-- state the batch began in, BEFORE any of them moves. A permanent granting the
-- others indestructible dies alone.
--
-- The gate also precedes the replacement loop (CR 614.7), so an indestructible
-- permanent consumes no regeneration shield.
--
-- This door and destroyReturning are the EFFECT's, which is why neither takes a
-- Parun.Types.DestructionCause (CR 122.1c's shield reads it); the rules' own
-- destructions come through destroyInBatch. The one exception is a destruction
-- among what replaced another, or one member's of a loop's action (asPartOf):
-- it takes that event's board and cause (Hyena Umbra's ruling).
destroy :: Settle.Settle -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game ()
destroy settle regenerability oids = Monad.void (destroyReturning settle regenerability oids)

-- destroy, answering with the permanents it ACTUALLY destroyed (CR 701.8b), an
-- indestructible (CR 702.12b) or regenerated (CR 701.8c) member not among them.
-- Each is the SETTLED object, which a CR 616.1 rewrite may have redirected to.
--
-- PAIRED with the CR 400.7 incarnation the graveyard move minted, the only one
-- a later clause can name ("put into a graveyard this way"). Nothing for a move
-- the CR 616.1 loop cancelled. The id says nothing about WHERE it landed (Rest
-- in Peace), so the reader asks the board.
destroyReturning :: Settle.Settle -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
destroyReturning settle regenerability oids = do
  replaced <- State.gets (Snapshots.enclosingEvent . GameState.snapshots)
  destroyIn settle (EnclosingEvent.board <$> replaced) (maybe DestructionCause.ByEffect EnclosingEvent.cause replaced) regenerability oids

-- destroy for a batch that is one PART of a larger simultaneous event, whose
-- board is `asOf`: CR 704.3's state-based-action check, whose
-- put-into-graveyard and destruction batches both stand on the board the pass
-- began in, so an animated Rest in Peace the pass itself buries still exiles
-- the card of the creature the pass destroys.
--
-- ASKS for the Parun.Types.DestructionCause, its caller being a rule: CR
-- 704.5g/h destroy with no effect involved, which CR 122.1c's replacement does
-- not reach.
destroyInBatch :: Settle.Settle -> GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game ()
destroyInBatch settle asOf cause regenerability oids = Monad.void (destroyIn settle (Just asOf) cause regenerability oids)

-- The shared body. Its readers do NOT all get the same board:
--
-- 1. The CR 616.1 replacement loops, the destruction's and the
-- put-into-graveyard that follows, collect from `gs`, the containing event's
-- board (CR 608.2f / 704.3), so an effect belonging to a permanent the same
-- event is removing still applies: a shield counter's (CR 122.1c,
-- Projection.shieldOf), static regeneration (CR 701.19b) and umbra armor (CR
-- 702.89a).
--
-- 2. The CR 702.12b gate reads `gs` too, or the answer would depend on an order
-- CR 608.2f gives nobody the right to decide.
--
-- 3. The existence filter reads `live`, NOT `gs` (CR 614.7): an object an
-- earlier part of the event already put into a graveyard is not there to be
-- destroyed, and no regeneration shield may be offered it. The reachable shape
-- is an Aura named by CR 704.5m and CR 704.5g in the same pass.
--
-- The whole body is ONE event (`simultaneously`, CR 608.2f): Day of Judgment's
-- deaths are CR 603.10a's own Example.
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
  -- CR 616.1 / 101.4: the members ask what replaces them in APNAP order:
  -- data/scenarios/cr-616-1-hex-s-destructions-are-replaced-in-turn-order.json.
  let grants = Projection.controlGrants gs
      doomed = Replacement.bySeat gs (\oid -> Projection.controllerOfGiven grants oid gs) (Caused.doomedAmong live gs oids)
  destroyed <- fmap Maybe.catMaybes . Traversable.for doomed $ \oid -> do
    settled <- resolveDestruction (Just gs) cause regenerability oid
    case settled of
      -- CR 701.8c: a regeneration effect REPLACED the destruction, so nothing was
      -- destroyed here and this member is not in the answer.
      Nothing -> pure Nothing
      -- The graveyard move follows the SETTLED object, so a rewrite redirecting
      -- the destruction is honoured. changeZone is a no-op for an object already
      -- gone, which is what makes naming the batch's members up front safe.
      Just target -> do
        arrived <- Core.removing Removal.Destruction target (Core.changeZoneInBatchReturning settle gs target Zone.Graveyard)
        pure (Just (target, arrived))
  Caused.asPartOf gs cause (Settle.queued settle)
  State.modify' (\g -> setQueue (before <> queue g) g)
  pure destroyed

-- destroyIn's first half for a batch on `asOf`: each member's destruction
-- through its CR 616.1 loop, answering the settled objects whose destruction
-- stands. What a replacement does instead (umbra armor's destruction of its
-- Aura, CR 702.89a) is queued, not run. The caller puts the answer into
-- graveyards and drains the queue itself: Parun.Engine.Sba does both after
-- Lich's Mirror's reset, which contests only what would really move.
destructionsStanding :: GameState.GameState -> DestructionCause.DestructionCause -> Regenerability.Regenerability -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
destructionsStanding asOf cause regenerability oids = do
  live <- State.get
  fmap Maybe.catMaybes (traverse (resolveDestruction (Just asOf) cause regenerability) (Caused.doomedAmong live asOf oids))
