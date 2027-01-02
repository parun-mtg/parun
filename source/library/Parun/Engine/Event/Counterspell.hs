{-# LANGUAGE Safe #-}

-- The countering funnel (CR 701.6).
module Parun.Engine.Event.Counterspell where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ManaRider as ManaRider
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Zone as Zone

-- The single countering funnel (CR 701.6a). A SPELL goes to its owner's
-- graveyard through the changeZone funnel, so redirects and CR 400.7 still
-- compose. An ABILITY ceases, which is no zone change for CR 614 to replace.
--
-- Each branch records its OWN event, a "counters a spell" trigger staying
-- silent on an ability. (data/scenarios/board-effect's Glen Elendra's Answer
-- cases)
--
-- THREE "can't be countered" gates (CR 101.2), all before the zone change; none
-- is targeting immunity, so none is in Target. CR 613.11's and CR 106.6's reach
-- a spell and an ability both and are asked ahead of the branch split; CR
-- 113.6g's, off the spell's own projection, only on the spell branch.
--
-- SpellCountered is recorded ALONGSIDE the Moved event, which alone cannot tell
-- a countered spell from one that RESOLVED into the same graveyard (CR 608.2n).
-- Nothing is recorded where nothing was countered (CR 603.2g): a gate, a
-- replaced countering, or a move the CR 616.1 loop cancelled.
--
-- `source` and `controller` are the countering spell or ability and its
-- controller (CR 405.4), taken from the caller: by the CR 117.5 scan the
-- controller can no longer be asked for exactly (see Parun.Types.Countering).
counter :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
counter settle source controller oid = do
  gs <- State.get
  Monad.void (counterOne settle gs (pure (Zone.Graveyard, LibraryPosition.defaultValue)) source source controller oid)

-- `counter` over a whole batch, answering with the objects it ACTUALLY
-- countered (CR 701.6a), not the batch it was handed: each VICTIM as the caller
-- named it, beside the incarnations its move minted (CR 400.7), none for an
-- ability.
--
-- `destinationOf` is where each countered SPELL goes, the battlefield one
-- entering under `controller` (CR 110.2a). Run only once the gates have passed,
-- so a destination a player chooses is asked only about a spell that is
-- countered.
--
-- The batch is ONE event (CR 608.2f), for a "one or more cards" trigger (CR
-- 603.2c) and for the order an owner arranges their cards in (CR 404.3). (the
-- swift-silence-* scenarios named for those rules)
counterReturning :: Settle.Settle -> (ObjectId.ObjectId -> Game.Type.Game (Zone.Zone, LibraryPosition.LibraryPosition)) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
counterReturning settle destinationOf counterer source controller victims = Record.simultaneously $ do
  before <- State.get
  fmap Maybe.catMaybes (traverse (\oid -> fmap (fmap ((,) oid)) (counterOne settle before (destinationOf oid) counterer source controller oid)) victims)

-- Counter ONE object, answering Nothing when it was not countered and the
-- incarnations its move minted when it was. A spell whose entry CR 101.2
-- refuses is still countered, into its owner's graveyard.
--
-- `counterer` is the countering spell or ability OBJECT on the stack, where
-- `source` is CR 113.7's source for an ability: "by blue or black spells"
-- (Autumn's Veil) is read off the first. `counter` passes one id for both.
--
-- `before` is the board CR 113.6g's condition is judged on, taken once before
-- any victim of the batch moves (CR 608.2f).
counterOne :: Settle.Settle -> GameState.GameState -> Game.Type.Game (Zone.Zone, LibraryPosition.LibraryPosition) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Seq.Seq ObjectId.ObjectId))
counterOne settle before destination counterer source controller oid = do
  gs <- State.get
  let countering victim caster =
        Countering.MkCountering
          { Countering.countered = oid,
            Countering.source = source,
            Countering.controller = controller,
            Countering.caster = caster,
            Countering.holder = Maybe.fromMaybe (Projection.defaultControllerOf victim) (Projection.controllerOf oid gs)
          }
  case Game.lookupObject oid gs of
    Nothing -> pure Nothing
    -- CR 613.11's gate, ahead of the branch split: it reaches spells and
    -- abilities both.
    Just _ | Caused.protectedFromCountering counterer oid gs -> pure Nothing
    -- CR 106.6 through CR 101.2, ahead of the branch split for the same reason.
    Just _ | ManaRider.uncounterable oid gs -> pure Nothing
    -- CR 701.6a, ahead of the CR 113.6g gate: the projection answers
    -- Counterable for an ability, which would fall through to the graveyard
    -- move.
    --
    -- CR 608.2h's record is filed as it ceases, for a clause that asks who
    -- controlled the ability once it has gone.
    -- (ertai-resurrected-counters-an-activated-ability-and-its-controller-draws)
    Just ability | Game.isAbility oid gs -> do
      State.modify' $ \g ->
        let ceased = Game.cease oid g
         in ceased {GameState.snapshots = (GameState.snapshots ceased) {Snapshots.lastKnown = maybe id (Map.insert oid) (Leave.lastKnownRecord g oid) (Snapshots.lastKnown (GameState.snapshots ceased))}}
      State.modify' (Record.recordEvent (GameEvent.AbilityCountered (countering ability Nothing)))
      pure (Just Seq.empty)
    -- CR 113.6g, its condition judged with the spell's controller as "you" on
    -- `before` (CR 608.2f, 608.2h), not after earlier victims moved (Exquisite
    -- Firecraft's ruling; exquisite-firecraft-*). Read off the projection, so a
    -- copy effect's values (CR 707.2, data/scenarios/transcantation) and a
    -- layer-6 wipe (CR 613.1f) both reach it. Framed by the spell's own
    -- bindings, so its announced X (CR 107.3a, data/scenarios/banefire) and its
    -- costs' slots answer, and by the board it became cast on (CR 601.2i;
    -- Dragonlord's Prerogative's scenarios).
    Just spell -> case PC.counterability (Projection.project oid gs) of
      Counterability.CantBeCountered condition
        | Foldable.all (Condition.holds (Projection.fullView before) (Projection.framedByBindings before (Object.bindings spell) (Projection.sourceContext before (Projection.controllerOf oid before) oid)) before oid) condition -> pure Nothing
      _ -> do
        -- CR 614.1a: a replaced countering, raised once the gates above have
        -- passed and before the destination is asked for: it puts the spell
        -- nowhere this funnel names and records no SpellCountered (Guile's
        -- rulings, 2007-10-01; data/scenarios/guile).
        replaced <-
          fmap Maybe.isNothing . Core.applyReplacementsIn settle Nothing Set.empty Set.empty $
            ProposedEvent.WouldCounter (countering spell (Game.casterOf oid gs))
        if replaced
          then pure Nothing
          else do
            (zone, position) <- destination
            moved <- Core.changeZoneWithCause settle Nothing (Relocation.plain oid zone) {Relocation.position = position, Relocation.under = Just controller}
            if Seq.null moved
              then pure Nothing
              else do
                State.modify' (Record.recordEvent (GameEvent.SpellCountered (countering spell (Game.casterOf oid gs))))
                pure (Just moved)
