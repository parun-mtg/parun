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
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

-- The single countering funnel (CR 701.6a -- not to be confused with putCounters
-- above, CR 122.6's counter markers).
--
-- Two endings, because that rule's last sentence is about a SPELL and its first
-- two about "a spell or ability". Which applies is decided by Game.isAbility, a
-- classification of the object's kind and never a question about the countering
-- effect:
--
--   * a SPELL goes to its owner's graveyard through the changeZone funnel, so
--     Rest in Peace's redirect and CR 400.7's new incarnation still compose;
--   * an ABILITY ceases (CR 701.6a). Not a zone change: an ability has no owner's
--     graveyard, nothing arrives anywhere, and there is no destination for CR 614
--     to replace.
--
-- Each branch records its OWN event -- GameEvent.SpellCountered and
-- GameEvent.AbilityCountered, over the same Countering payload. Two arms rather
-- than one widened arm because Baral, Chief of Compliance's reader asks about
-- countering A SPELL and must stay silent on the ability branch; Parun.BoardEffectSpec's
-- GlenElendrasAnswer groups are the fence. What a countered ability leaves
-- BESIDES the event is counterReturning's answer, which is the RESOLUTION's own
-- tally (Glen Elendra's Answer's "countered this way") and not a look-back.
--
-- TWO "can't be countered" gates, one per carrier. CR 101.2 makes either the whole
-- story: the countering effect resolves and does nothing. Neither is targeting
-- immunity -- neither rule grants shroud -- which is why the gates are here and
-- not in Target. They precede the zone change for destroy's CR 614.7 reason.
--
--   * CR 113.6g's, read off the SPELL's own projection (Rending Volley), a
--     copiable value (CR 707.2). Self-referential by that rule's own wording --
--     "an object's ability that states IT can't be countered" -- so it is asked
--     only on the spell branch: an ability on the stack has no card for it to be
--     printed on.
--   * CR 611.1 / 613.11's, asked of Parun.Engine.PlayerEffect (Spider-Punk). That
--     one is an ability of a BATTLEFIELD PERMANENT about other objects, so it is
--     gathered from the battlefield like any other player effect and reaches BOTH
--     of CR 701.6a's subjects -- which is why it, unlike the gate above, is asked
--     ahead of the branch split rather than inside one branch. It is asked of the
--     VICTIM's controller: CR 113.8 for an ability, CR 601.2a for a spell.
--
-- On the spell branch, records a SpellCountered ALONGSIDE the zone change's Moved
-- event, never instead of it: the Moved event is the CR 400.7 change and this one
-- is what the change WAS. That is what distinguishes a countered spell from one
-- that RESOLVED into the same graveyard (CR 608.2n), and what survives Rest in
-- Peace redirecting the destination.
--
-- Nothing is recorded on any of the paths that do NOT counter, which CR 603.2g
-- makes mandatory rather than tidy: an id with no object; any of the three
-- can't-be-countered gates, since through CR 101.2 such a spell was never
-- countered; a countering a CR 614.1a replacement took (Guile's), which its
-- ruling says never happened; and a move the CR 616.1 loop cancelled, which
-- leaves the spell on the stack. The ability branch is not one of them -- that countering really
-- happened, and CR 701.6a leaving no object behind is exactly why the event is
-- the only record of it.
--
-- `source` and `controller` are the countering spell or ability and its controller
-- (CR 405.4), taken from the caller rather than re-derived: by the time the CR
-- 117.5 scan reads this event the controller can no longer be asked for exactly
-- (see Parun.Types.Countering).
counter :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
counter settle source controller oid = do
  gs <- State.get
  Monad.void (counterOne settle gs (pure (Zone.Graveyard, LibraryPosition.defaultValue)) source source controller oid)

-- counter over a whole batch, answering with the objects it ACTUALLY countered
-- (CR 701.6a) -- which is emphatically not the batch it was handed: an id naming
-- no object, any can't-be-countered gate, a replaced countering (Guile), and
-- a move the CR 616.1 loop cancelled each leave their victim out of the
-- answer.
--
-- Each VICTIM as the caller named it, beside the incarnations its move minted
-- (CR 400.7). Swift Silence's "draw a card for each spell countered this way"
-- and Glen Elendra's Answer's "for each spell and ability countered this way"
-- want how many, which Parun.Engine.Resolve binds as an amount, and Green
-- Slime's "if a permanent's ability is countered this way" wants WHICH, walked
-- to its CR 113.7 source under the id the caller named. Delay's "exile it with
-- three time counters on it" wants the incarnation. An ability leaves no new
-- object at all (CR 701.6a), so it has none.
--
-- `destinationOf` is where each countered SPELL goes: CR 701.6a's graveyard, or
-- the zone a Parun.Types.CounterDestination names instead -- Delay's exile,
-- Remand's hand, Memory Lapse's library top, Desertion's battlefield, which the
-- card enters under `controller` (CR 110.2a's "under your control"). A Game
-- action, run only once the gates have passed, so a destination whose end a
-- player chooses (Hinder) asks only about a spell that is countered.
--
-- The batch is ONE event (CR 608.2f): a "one or more cards" trigger fires once
-- for it (CR 603.2c), and each owner arranges the cards it puts into their
-- graveyard (CR 404.3). The swift-silence-* scenarios named for those rules
-- prove both.
--
-- A second door rather than a return type on `counter`, the destroyReturning
-- posture: only the Counter opcode's bound slots use the answer.
counterReturning :: Settle.Settle -> (ObjectId.ObjectId -> Game.Type.Game (Zone.Zone, LibraryPosition.LibraryPosition)) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
counterReturning settle destinationOf counterer source controller victims = Record.simultaneously $ do
  before <- State.get
  fmap Maybe.catMaybes (traverse (\oid -> fmap (fmap ((,) oid)) (counterOne settle before (destinationOf oid) counterer source controller oid)) victims)

-- The shared body of both doors: counter ONE object, answering Nothing when it
-- was not countered and the incarnations its move minted when it was.
--
-- A spell whose entry CR 101.2 refuses is still countered: the funnel's CR
-- 608.3e-shaped arm puts it into its owner's graveyard and answers that
-- incarnation, which is CR 701.6a's own ending.
--
-- `counterer` is the countering spell or ability OBJECT on the stack, where
-- `source` is CR 113.7's source for an ability: Autumn's Veil's "by blue or
-- black spells" is read off the first, so an ability from a blue permanent
-- still counters (its ruling). `counter`, which counters as a spell does,
-- passes one id for both.
--
-- `before` is the board CR 113.6g's condition is judged on: the batch's, taken
-- once by counterReturning before any victim moves (CR 608.2f).
counterOne :: Settle.Settle -> GameState.GameState -> Game.Type.Game (Zone.Zone, LibraryPosition.LibraryPosition) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Seq.Seq ObjectId.ObjectId))
counterOne settle before destination counterer source controller oid = do
  gs <- State.get
  let countering caster =
        Countering.MkCountering
          { Countering.countered = oid,
            Countering.source = source,
            Countering.controller = controller,
            Countering.caster = caster
          }
  case Game.lookupObject oid gs of
    Nothing -> pure Nothing
    -- CR 613.11's gate first, ahead of the branch split, because it is the one
    -- that reaches both of CR 701.6a's subjects.
    Just _ | Caused.protectedFromCountering counterer oid gs -> pure Nothing
    -- CR 106.6 through CR 101.2, and ahead of the branch split for CR 613.11's
    -- reason: rule 106.6 says an additional effect "affects the spell or
    -- ability that mana is spent on", so both of CR 701.6a's subjects are in
    -- reach. Both records exist: Parun.Engine.Cost.recordPayment writes a cast's
    -- units onto the spell and an activation's onto the CR 602.2a ability object.
    --
    -- The typed question again, so this module never sees a ManaRiderEffect
    -- constructor; Parun.Engine.ManaRider is where the casing lives.
    Just _ | ManaRider.uncounterable oid gs -> pure Nothing
    -- CR 701.6a, reached before the CR 113.6g gate because that gate asks about a
    -- spell's own card and an ability has none -- the projection answers
    -- Counterable for one, so asking first would fall through to the graveyard
    -- move by accident.
    --
    -- CR 608.2h's record is filed as it ceases, as the zone-change funnel files a
    -- countered spell's: Ertai Resurrected's "its controller draws a card" asks
    -- who controlled the ability once it has gone. The
    -- ertai-resurrected-counters-an-activated-ability-and-its-controller-draws
    -- scenario proves it.
    Just _ | Game.isAbility oid gs -> do
      State.modify' $ \g ->
        let ceased = Game.cease oid g
         in ceased {GameState.snapshots = (GameState.snapshots ceased) {Snapshots.lastKnown = maybe id (Map.insert oid) (Leave.lastKnownRecord g oid) (Snapshots.lastKnown (GameState.snapshots ceased))}}
      State.modify' (Record.recordEvent (GameEvent.AbilityCountered (countering Nothing)))
      pure (Just Seq.empty)
    -- CR 113.6g, its condition judged with the spell's controller as "you" on
    -- `before`, the board as the batch began (CR 608.2f, 608.2h), not after
    -- earlier victims moved (Exquisite Firecraft's ruling). The scenarios
    -- exquisite-firecraft-* prove it; data/scenarios/banefire proves the
    -- condition reads the spell's announced X (CR 107.3a). Read off the
    -- projection, so a copy effect's values (CR 707.2) and a layer-6 wipe (CR
    -- 613.1f) both reach it; data/scenarios/transcantation proves the first.
    -- Framed by the spell's own bindings, so its costs' slots answer
    -- Quantity.WasBound, and by the board it became cast on (CR 601.2i) through
    -- sourceContext: Dragonlord's Prerogative's "if you revealed a Dragon card or
    -- controlled a Dragon as you cast this spell", which its scenarios prove.
    Just spell -> case PC.counterability (Projection.project oid gs) of
      Counterability.CantBeCountered condition
        | Foldable.all (Condition.holds (Projection.fullView before) (Projection.framedByBindings before (Object.bindings spell) (Projection.sourceContext before (Projection.controllerOf oid before) oid)) before oid) condition -> pure Nothing
      _ -> do
        -- CR 614.1a: Guile's "would counter a spell", raised once the gates
        -- above have passed (a spell that can't be countered would not be) and
        -- before the destination is asked for: a replaced countering never
        -- puts the spell anywhere this funnel names, Remand's hand or Hinder's
        -- library end included, and records no SpellCountered (the ruling's
        -- "never actually countered"). data/scenarios/guile proves it.
        replaced <-
          fmap Maybe.isNothing . Core.applyReplacementsIn settle Nothing Set.empty Set.empty $
            ProposedEvent.WouldCounter (countering (Game.casterOf oid gs))
        if replaced
          then pure Nothing
          else do
            (zone, position) <- destination
            moved <- Core.changeZoneAttaching settle Nothing Set.empty oid zone position Nothing TapState.Untapped Map.empty (Just controller) Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
            if Seq.null moved
              then pure Nothing
              else do
                State.modify' (Record.recordEvent (GameEvent.SpellCountered (countering (Game.casterOf oid gs))))
                pure (Just moved)
