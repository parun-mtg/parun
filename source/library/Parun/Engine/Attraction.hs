{-# LANGUAGE Safe #-}

-- | CR 718 and CR 701.51: a player's Attraction deck and opening an Attraction
-- from it, and the move off the top of a supplementary deck that the Unstable
-- FAQ's assemble shares with it (Parun.Engine.Contraption). Rolling to visit (CR
-- 701.52) is a die roll and lives with the CR 706 pipeline in
-- Parun.Engine.Resolve.Effect; Parun.Engine.Engine runs it as CR 703.4g's
-- turn-based action.
module Parun.Engine.Attraction where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

-- | CR 718.2: top card first.
deckOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
deckOf = Game.sideDeckOf SideDeck.Attraction

-- | CR 718.4 and the Unstable FAQ: an Attraction for the roll to visit, a
-- Contraption for the crank. Read off the projection, against one gather rather
-- than one per permanent.
controlsSubtype :: Subtype.Subtype -> PlayerId.PlayerId -> GameState.GameState -> Bool
controlsSubtype subtype pid = not . Foldable.null . controlledOf subtype pid

controlledOf :: Subtype.Subtype -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
controlledOf subtype pid gs =
  let cands = Projection.gather gs
   in filter (\oid -> Set.member subtype (PC.subtypes (Projection.projectFrom cands oid gs))) (Projection.controls pid gs)

-- | CR 701.52a: the Attractions this player's roll to visit visits, by the
-- numbers lit up on the printings (data/scenarios/attraction's
-- cr-701-52a-an-attraction-that-is-no-longer-an-artifact-is-not-visited).
visited :: PlayerId.PlayerId -> Natural.Natural -> GameState.GameState -> Set.Set ObjectId.ObjectId
visited pid result gs = Set.fromList (filter (\oid -> Set.member result (Game.lightsOf oid gs)) (controlledOf (Subtype.Listed ListedSubtype.Attraction) pid gs))

-- | CR 701.51b: move the top card of this player's Attraction deck onto the
-- battlefield under their control. GameEvent.PlayerActed is recorded only when
-- the card reached the battlefield, since an entry prevented or replaced opens
-- nothing that triggers (CR 701.51c).
open :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
open settle pid = do
  entered <- enterTop settle SideDeck.Attraction pid
  Monad.unless (Foldable.null entered) $
    State.modify' (Event.recordAct PlayerAction.OpenAttraction pid)

-- | CR 701.51b and the Unstable FAQ's assemble: move the top card of this
-- player's deck of this kind onto the battlefield under their control, answering
-- what reached it. Through Event.changeZoneEntering, so an entry replacement or
-- prohibition applies as to any other entry (CR 701.51c). An empty deck moves
-- nothing (CR 609.3; the FAQ for an empty Contraption deck).
enterTop :: Settle.Settle -> SideDeck.SideDeck -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
enterTop settle kind pid = do
  gs <- State.get
  case Game.sideDeckOf kind pid gs of
    [] -> pure []
    top : _ -> do
      entered <- Event.changeZoneEntering settle top Zone.Battlefield LibraryPosition.defaultValue riders (Just pid)
      after <- State.get
      pure (filter (\x -> Set.member x (GameState.battlefield after)) (Foldable.toList entered))

-- CR 701.51b states no riders, nor does the FAQ's assemble: the card enters
-- untapped, face up and with no counters.
riders :: EntryRiders.EntryRiders Natural.Natural ability
riders =
  EntryRiders.defaultValue
