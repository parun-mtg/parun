{-# LANGUAGE Safe #-}

-- | Unstable's Contraptions: assembling one from the Contraption deck onto a
-- sprocket, reassembling one onto another, and the crank at the beginning of
-- its controller's upkeep. CR 701.45a leaves Unstable's mechanics out of the
-- rules, so the ground truth is the Unstable FAQ (2017-12-06) and the Gatherer
-- rulings of 2018-01-19 on its Contraptions (Arms Depot's, for one), the later
-- of the two where they part.
--
-- Casing on sprockets is the closed half reading those rules, as
-- Parun.Engine.SpaceSculptor reads CR 702.158's sectors: what a reader learns
-- here is which sprocket a permanent is on, never which card put it there.
module Parun.Engine.Contraption where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Attraction as Attraction
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Sector as Sector
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Subtype as Subtype

-- | The FAQ's assemble: this player -- or the permanent assembling for them,
-- which Steamflogger Boss's row reads -- reveals the top card of their
-- Contraption deck and puts it face up onto one of their sprockets, chosen for
-- each Contraption apart ("you choose individually for each one"). Proposed
-- first as WouldPerform, so a row can change how many. An empty deck
-- assembles nothing and loses nobody the game. Each is an event of its own, so
-- an intervening "if" reads the board before the next (CR 603.4):
-- cr-603-4-guardian-project-reads-the-first-of-two-assembled-arms-depots-before-the-second.
assemble :: Settle.Settle -> Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
assemble settle assembler pid = do
  outcome <- Event.applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.Assemble assembler pid 1)
  Foldable.for_ (outcome >>= Replacement.asPerformed PlayerInstruction.Assemble) $ \(assembling, times) ->
    Monad.replicateM_ (Natural.toIntSaturating times) (assembleOne settle assembling *> State.modify' Trigger.fileBoards)

-- One Contraption: onto the battlefield first, then onto the sprocket its
-- controller picks, so the card is face up when the choice is put and an entry
-- a replacement kept off the battlefield asks nothing. Three sprockets are
-- always three candidates, so the prompt is never elided.
assembleOne :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
assembleOne settle pid = do
  entered <- Attraction.enterTop settle SideDeck.Contraption pid
  Foldable.for_ entered $ \oid -> do
    picked <- Game.chooseAmong (\decider who -> Prompt.ChooseDesignation decider who oid) pid (NonEmpty.toList Sector.sprockets)
    Foldable.for_ picked (State.modify' . putOnSprocket oid)

-- Mark this permanent as on this sprocket, and on no other.
putOnSprocket :: ObjectId.ObjectId -> Designation.Designation -> GameState.GameState -> GameState.GameState
putOnSprocket oid sprocket gs =
  let move o = o {Object.designations = Set.insert sprocket (Set.filter (not . Sector.isSprocket) (Object.designations o))}
   in gs {GameState.objects = Map.adjust move oid (GameState.objects gs)}

-- | The FAQ's reassemble, by this player, of each of these permanents in turn.
-- One they control moves from its sprocket to either of their other two
-- (Cogmentor's ruling); one they don't is first handed to `gainControl` and
-- moves onto any of their three (Suspicious Nanny's reminder text). It never
-- leaves the battlefield. Two candidates or three, so the prompt is never
-- elided. A permanent no longer on the battlefield is not moved.
--
-- Implementation-defined: one whose control the gain did not reach is not
-- moved either, the FAQ being silent on a control change that fails.
reassemble :: (ObjectId.ObjectId -> Game.Type.Game ()) -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game ()
reassemble gainControl pid oids = Foldable.for_ oids $ \oid -> do
  before <- State.get
  Monad.when (Set.member oid (GameState.battlefield before)) $ do
    let held = Projection.controllerOf oid before == Just pid
        current = maybe Set.empty (Set.filter Sector.isSprocket . Object.designations) (Game.lookupObject oid before)
        offered = if held then filter (\x -> Set.notMember x current) (NonEmpty.toList Sector.sprockets) else NonEmpty.toList Sector.sprockets
    Monad.unless held (gainControl oid)
    after <- State.get
    Monad.when (Set.member oid (GameState.battlefield after) && Projection.controllerOf oid after == Just pid) $ do
      picked <- Game.chooseAmong (\decider who -> Prompt.ChooseDesignation decider who oid) pid offered
      Foldable.for_ picked (State.modify' . putOnSprocket oid)

-- | The FAQ: "any Contraption that's on the battlefield and wasn't assembled
-- immediately heads to the scrapyard" -- a Contraption on no sprocket, judged
-- against the projection a state-based pass took (Parun.Engine.Sba). Only
-- assemble and reassemble put one on a sprocket, so a copy (Phyrexian
-- Metamorph's) and a Contraption that left and came back are on none.
unassembled :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [ObjectId.ObjectId]
unassembled pcs gs =
  filter (\oid -> maybe False (Set.member Subtype.Contraption . PC.subtypes) (Map.lookup oid pcs) && maybe False (not . Foldable.any Sector.isSprocket . Object.designations) (Game.lookupObject oid gs)) (Set.toList (GameState.battlefield gs))

-- | Which sprocket this player's CRANK! counter is on.
crankCounterOf :: PlayerId.PlayerId -> GameState.GameState -> Designation.Designation
crankCounterOf pid gs = maybe (NonEmpty.last Sector.sprockets) Player.crankCounter (Map.lookup pid (GameState.players gs))

-- | The Gatherer rulings: this player's CRANK! counter moves to their next
-- sprocket, and they may crank any number of the Contraptions on it, each
-- cranking triggering that Contraption's "whenever you crank this
-- Contraption". The upkeep's crank runs this only if they control a
-- Contraption (Parun.Engine.Engine); Clock of DOOOOOOOOOOOOM!'s (Effect.Crank)
-- runs it regardless, its text having no such condition. The FAQ's "at the
-- start of your turn, if you have any assembled Contraptions" is the earlier
-- wording of the upkeep's.
--
-- Cranking is always optional, so the Contraptions are offered as any number,
-- none included, and asked even of one; the answer is filtered against what was
-- offered. Their abilities are then ordered as any triggers are (CR 603.3b),
-- which is the FAQ's "in any order".
crank :: PlayerId.PlayerId -> Game.Type.Game ()
crank pid = do
  gs <- State.get
  let next = Sector.nextSprocket (crankCounterOf pid gs)
  State.modify' (\g -> g {GameState.players = Map.adjust (\p -> p {Player.crankCounter = next}) pid (GameState.players g)})
  moved <- State.get
  let onIt oid = maybe False (Set.member next . Object.designations) (Game.lookupObject oid moved)
      candidates = filter (\oid -> onIt oid && Set.member Subtype.Contraption (Projection.subtypesOf oid moved)) (Projection.controls pid moved)
  case candidates of
    [] -> pure ()
    -- The prompt's object is the first Contraption offered: the upkeep's
    -- crank, a turn-based action, has no source of its own to name.
    first : _ -> do
      chosen <- Game.choose (Prompt.ChooseAnyNumber (Decide.deciderFor pid moved) pid first AnyNumberOf.ToCrank candidates Nothing Seq.empty)
      Foldable.for_ (filter (\x -> Set.member x chosen) candidates) $ \oid ->
        State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Crank oid Nothing Nothing [] Nothing)))
