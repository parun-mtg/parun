{-# LANGUAGE Safe #-}

-- | What a turn was like at its most extreme (CR 608.2i), which no event tells:
-- sampled as the turn begins, after every action of a resolution
-- (Resolve.Common.observeAction) and at every settle (Engine.settlePasses).
module Parun.Engine.HighMark where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- | Raise TurnRegisters.mostOnStack to what the stack holds now.
sampleStack :: GameState.GameState -> GameState.GameState
sampleStack gs =
  let now = sourcesOnStack gs
   in if now > TurnRegisters.mostOnStack (GameState.turn gs)
        then gs {GameState.turn = (GameState.turn gs) {TurnRegisters.mostOnStack = now}}
        else gs

-- | Every spell, and the abilities with each source once (Geometric Weird's
-- ruling, 2019-11-12), so a spell counts beside its own ability. An ability
-- with no source (CR 726.2) shares one with no other.
sourcesOnStack :: GameState.GameState -> Natural.Type.Natural
sourcesOnStack gs =
  let stack = TurnRegisters.stack (GameState.turn gs)
      sources = Maybe.mapMaybe (\oid -> Game.abilitySourceOf oid gs) stack
   in Natural.length stack - Natural.length sources + Natural.length (Set.fromList sources)

-- | Add to TurnRegisters.wayBehind everyone way behind now, reporting whether
-- any was new. `pcs` is the current state's whole-board projection.
sampleWayBehind :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Game.Type.Game Bool
sampleWayBehind pcs = do
  gs <- State.get
  let before = TurnRegisters.wayBehind (GameState.turn gs)
      after = Set.union before (wayBehindNow pcs (Set.toList (Set.difference (Set.fromList (Game.stillPlaying gs)) before)) gs)
      grown = after /= before
  Monad.when grown (State.put gs {GameState.turn = (GameState.turn gs) {TurnRegisters.wayBehind = after}})
  pure grown

-- | Knight of Lost Causes: those of the players asked about one of whose
-- opponents (CR 801.11) has 10 or more life than them, controls at least three
-- more creatures or has at least three more cards in hand.
wayBehindNow :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [PlayerId.PlayerId] -> GameState.GameState -> Set.Set PlayerId.PlayerId
wayBehindNow pcs asked gs =
  let isCreature oid = Foldable.any (Set.member CardType.Creature . PC.cardTypes) (Map.lookup oid pcs)
      there = filter isCreature (Set.toList (GameState.battlefield gs))
      grants = Projection.controlGrants gs
      -- Fewer than three set nobody three apart, and the grants are the
      -- expensive part.
      controllers = if Foldable.null (drop 2 there) then [] else Maybe.mapMaybe (\oid -> Projection.controllerOfGiven grants oid gs) there
      creatures = Map.fromListWith (+) (fmap (\pid -> (pid, 1 :: Integer)) controllers)
      life pid = maybe 0 Player.life (Map.lookup pid (GameState.players gs))
      hand pid = toInteger (Foldable.length (Game.cardsIn Zone.Hand pid gs))
      ahead by measure you them = measure them >= measure you + by
      behind you them = ahead 10 life you them || ahead 3 hand you them || ahead 3 (\pid -> Map.findWithDefault 0 pid creatures) you them
   in Set.fromList (filter (\you -> Foldable.any (behind you) (filter (\them -> Game.inRangeOf you them gs) (Game.opponentsOf you gs))) asked)
