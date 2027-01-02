{-# LANGUAGE Safe #-}

-- Memory Bank's bank: a card cast from its owner's hand is exiled as it
-- resolves until the match ends (CR 100.6a), and its owner may cast it from
-- exile in another game of the match. Each later game begins with it in exile:
-- docs/decisions/whether-a-banked-card-cast-from-exile-stays-banked.md.
module Parun.Engine.Bank where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.Banked as Banked
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Zone as Zone

-- This card, just exiled by bank, on the match's books. Nothing lets its owner
-- cast it in this game.
record :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
record = enroll False

-- A card on the match's books, once: one banked again is as it was.
enroll :: Bool -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
enroll earlier oid gs = Maybe.fromMaybe gs $ do
  obj <- Game.lookupObject oid gs
  identity <- Object.identity obj
  Source.OfCard printing <- Just (Object.source obj)
  let match = GameState.match gs
  pure gs {GameState.match = match {MatchScope.banked = Map.insertWith (\_ old -> old) identity (Banked.MkBanked printing earlier) (MatchScope.banked match)}}

-- This card, put into exile as the game is built, banked in an earlier game of
-- the match.
begin :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
begin oid gs = enroll True oid gs {GameState.objects = Map.adjust (castable oid) oid (GameState.objects gs)}

-- CR 601.3: a banked card as another game begins, its owner's to cast.
castable :: ObjectId.ObjectId -> Object.Object -> Object.Object
castable oid obj = obj {Object.playPermissions = [(ExilePlayPermission.defaultValue (Object.owner obj) oid) {ExilePlayPermission.verb = PermissionVerb.Cast}]}

-- CR 728.1: a restarted game is another game of the match, so every banked card
-- of a player in it, wherever it is, begins it in exile. Answers those cards.
restart :: GameState.GameState -> (Set.Set ObjectId.ObjectId, GameState.GameState)
restart gs =
  let banked obj = case Object.source obj of
        Source.OfCard _ -> Foldable.any (\x -> Map.member x (MatchScope.banked (GameState.match gs))) (Object.identity obj) && Foldable.elem (Object.owner obj) (Game.stillPlayingInOrder gs)
        _ -> False
      oids = Map.keysSet (Map.filter banked (GameState.objects gs))
      beginning oid obj = castable oid (Object.newIncarnation obj) {Object.zone = Zone.Exile}
   in ( oids,
        gs
          { GameState.objects = Map.mapWithKey (\oid obj -> if Set.member oid oids then beginning oid obj else obj) (GameState.objects gs),
            GameState.exile = Set.union oids (GameState.exile gs),
            -- One can be there face down (CR 708.2a), and Setup.exemptFrom would
            -- leave it.
            GameState.battlefield = Set.difference (GameState.battlefield gs) oids
          }
      )
