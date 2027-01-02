{-# LANGUAGE Safe #-}

-- Mary O'Kill's switch: a card in a hand takes a permanent's place.
module Parun.Engine.Event.Switch where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.CommandZone as CommandZone
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- `oid`, a permanent, is represented by the card `card` from then on, and is
-- otherwise what it was: docs/decisions/what-a-switched-creature-keeps.md.
-- Nothing enters or leaves the battlefield, so no event is recorded. The card
-- that was there goes to its owner's hand, every card of a merged or melded
-- permanent alike, or as a commander to the command zone (CR 903.9b); a token
-- ceases to exist (CR 111.7).
--
-- Perpetual changes follow each card (Carry.perpetuate).
switch :: ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
switch oid card = do
  before <- State.get
  Foldable.for_ ((,) <$> Game.lookupObject oid before <*> Game.lookupObject card before) $ \(permanent, arriving) -> do
    (settled, split) <- CommandZone.offerCommandZone (ZoneChange.MkZoneChange {ZoneChange.departed = oid, ZoneChange.object = oid, ZoneChange.from = Zone.Battlefield, ZoneChange.to = Zone.Hand})
    let bare = Object.newIncarnation permanent
        leaving = case Object.source permanent of
          Source.OfCard _ -> [(bare, ZoneChange.to settled)]
          source -> do
            component <- Foldable.toList (Game.componentsOf source)
            Monad.guard (not (Game.componentIsToken component))
            pure (Game.representComponent component bare, if Foldable.elem (Game.printingOfComponent component) split then Zone.Command else ZoneChange.to settled)
        shown = Game.cardOf card before >>= \printed -> Card.enteringFace printed (Object.face arriving)
        became obj =
          obj
            { Object.source = Object.source arriving,
              Object.identity = Object.identity arriving,
              Object.duplicate = Object.duplicate arriving,
              Object.face = shown,
              Object.prototyped = False,
              Object.bindings = Binding.withoutCopies (Object.bindings obj)
            }
        replaced gs = gs {GameState.objects = Map.adjust became oid (GameState.objects gs)}
    State.modify' (\gs -> Leave.forgetObject gs card)
    State.modify' (replaced . Game.supersedeStoredCopies (Set.singleton oid) . Game.setOwner oid (Object.owner arriving))
    arrivals <- Traversable.for leaving $ \(obj, zone) ->
      Mint.placeObject (Object.owner obj) (\ts -> obj {Object.zone = zone, Object.timestamp = ts}) zone LibraryPosition.defaultValue
    Carry.perpetuate oid (Seq.fromList arrivals)
    Carry.perpetuate card (Seq.singleton oid)
