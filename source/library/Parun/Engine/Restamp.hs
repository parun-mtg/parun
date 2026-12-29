{-# LANGUAGE Safe #-}

-- Covers CR 613.7m: the relative order of the timestamps several objects receive
-- at the same moment. One function, shared by every road that restamps a batch.
module Parun.Engine.Restamp where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone

-- | CR 613.7m: the order a batch of objects receiving timestamps at the same
-- moment receives them in. The RESULT is the caller's fold order, so whatever
-- comes back first takes the EARLIER stamp.
--
-- APNAP (CR 101.4) over the seat each object belongs to, then that seat's own
-- choice among the objects it holds, one Prompt.OrderTimestamps per group. A
-- group is the object's controller's, or its owner's where it has none (CR
-- 108.4a). An id no longer in the game sorts last and asks nobody.
--
-- The rule NAMES only the active player's choice and then says "followed by
-- each other player in turn order", read as each seat ordering its own group:
-- the engine may not choose.
--
-- Asked at two or more, whether or not the relative stamp is ever read, which
-- this cannot know. Elided only where the members are all interchangeable
-- (Parun.Engine.Interchangeable, the earliest-stamped against each other
-- member, which covers every stamp between them): data/scenarios/restamp's
-- "identical tokens created together ask no order" proves it. Game.permute
-- keeps the engine's order for a non-permutation answer.
--
-- Proved by Parun.RestampSpec, whose two boards separate the keys.
order :: [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
order oids = do
  gs <- State.get
  let apnap = Game.apnapOrder gs
      last_ = Foldable.length apnap
      rank oid = maybe last_ (\pid -> Maybe.fromMaybe last_ (List.elemIndex pid apnap)) (Projection.View.controllerOf oid gs)
      -- Ascending object id within a seat, so a batch nobody is asked about is
      -- still deterministic.
      groups = List.groupBy (\a b -> rank a == rank b) (List.sortOn (\oid -> (rank oid, oid)) oids)
      pcs = Projection.projectAll gs
      stampOf oid = fmap Object.timestamp (Game.lookupObject oid gs)
      alike group = case List.sortOn stampOf group of
        earliest : rest -> Foldable.all (Interchangeable.objectsAmong pcs gs (earliest : rest) earliest) rest
        [] -> True
      ask group = case group of
        first_ : _ : _
          | not (alike group),
            Just pid <- Projection.View.controllerOf first_ gs -> do
              answer <- Game.choose (Prompt.OrderTimestamps (Decide.deciderFor pid gs) pid group)
              pure (Game.permute group answer)
        _ -> pure group
  fmap Foldable.concat (traverse ask groups)

-- | CR 713.8b / 731.3b: the exception to `order` -- ONE player, the one who
-- exiled a melded or merged permanent, orders the cards it became, which have
-- just been put into exile with stamps from `start` on. Permutes those stamps in
-- place (`reassign`); asked at two or more, filtered by Game.permute.
orderFor :: PlayerId.PlayerId -> Timestamp.Timestamp -> [ObjectId.ObjectId] -> Game.Type.Game ()
orderFor pid start arrivals = case arrivals of
  _ : _ : _ -> do
    gs <- State.get
    answer <- Game.choose (Prompt.OrderTimestamps (Decide.deciderFor pid gs) pid arrivals)
    State.modify' (reassign start (Game.permute arrivals answer))
  _ -> pure ()

-- | CR 613.7m over a batch that has ALREADY entered the battlefield (CR 613.7d)
-- at one moment: `arrivals` in the order they arrived, `start` the first
-- stamp the batch could have minted. Asked AFTER the arrivals, because what
-- an arrival is (its controller, its host, the object a copy entry chose) is
-- settled only as it enters.
--
-- An in-place PERMUTATION of the stamps the batch minted, never fresh ones, so
-- nothing outside the batch moves relative to it. Each arrival carries the
-- stamps its own entry minted with it: its counters' (CR 613.7c) and the stored
-- effects it sources. The canonical answer is the arrival order itself.
--
-- Battlefield arrivals only. Elsewhere an object's stamp is read by
-- Quantity.lastCardExiledWith, whose only simultaneous batch is CR 713.8b's
-- (`orderFor`), and by its own static abilities functioning there (CR 113.6, CR
-- 613.7a), none of which writes a characteristic an order could change (MTGJSON
-- 2026-08-23). A card whose graveyard ability set such a value would refute
-- that.
--
-- Proved by Parun.RestampSpec's Replenish and Rite of Replication boards, and
-- by data/scenarios/restamp's "orders permanents returning together" pair.
--
-- Inside a CR 608.2f action (Event.together) the batch is only noted, and the
-- action's whole batch is settled once as it ends, whichever instruction or
-- iteration did it. Proved by Parun.RestampSpec's Mirror Match board, and on
-- the conjure road by its Ornate Imitations board.
settle :: Timestamp.Timestamp -> [ObjectId.ObjectId] -> Game.Type.Game ()
settle start arrivals = do
  gs <- State.get
  case Scratch.enteringTogether (GameState.scratch gs) of
    Just batch
      | Foldable.null arrivals -> pure ()
      | otherwise -> State.put gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringTogether = Just batch {EnteringTogether.arrivals = EnteringTogether.arrivals batch <> Seq.fromList arrivals}}}
    Nothing -> do
      ordered <- order (filter (\oid -> fmap Object.zone (Game.lookupObject oid gs) == Just Zone.Battlefield) arrivals)
      State.modify' (reassign start ordered)
      -- CR 603.10: the board just after the entry is the one under the chosen
      -- stamps. data/scenarios/restamp's "an enters trigger reads the chosen
      -- stamps" pair (Kiora beside Replenish's Humility) proves it.
      State.modify' (\after -> Foldable.foldr Trigger.resampleEntry after ordered)

-- The permutation `settle` asks for: the batch's stamps, pooled and sorted, dealt
-- out again block by block in `ordered`, each block in its own old order.
reassign :: Timestamp.Timestamp -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
reassign start ordered gs =
  let objects = GameState.objects gs
      effects = StoredEffects.continuousEffects (GameState.stored gs)
      fresh ts = ts >= start
      blockOf oid =
        let own = foldMap (\obj -> Object.timestamp obj : filter fresh (Map.elems (Object.counterTimestamps obj) <> fmap StickerPlacement.timestamp (Foldable.toList (Object.stickers obj)))) (Map.lookup oid objects)
            sourced = fmap ContinuousEffect.timestamp (filter (\e -> (ContinuousEffect.source e == oid) && fresh (ContinuousEffect.timestamp e)) effects)
         in Set.toAscList (Set.fromList (own <> sourced))
      -- A stamp two blocks share -- one an instruction minted for all of them --
      -- stays with the first, so the pool deals each stamp out once.
      dealt = snd (Foldable.foldl' (\(seen, acc) ts -> if Set.member ts seen then (seen, acc) else (Set.insert ts seen, acc <> [ts])) (Set.empty, []) (Foldable.concatMap blockOf ordered))
      mapping = Map.fromList (zip dealt (List.sort dealt))
      remap ts = Map.findWithDefault ts ts mapping
      member x = Foldable.elem x ordered
      -- CR 613.7k: a sticker's stamp is dealt out with its object's block, so
      -- it stays right after the object's. A regression fence: no test reorders
      -- a stickered entrant.
      restampObject oid obj
        | member oid = obj {Object.timestamp = remap (Object.timestamp obj), Object.counterTimestamps = fmap remap (Object.counterTimestamps obj), Object.stickers = fmap (\p -> p {StickerPlacement.timestamp = remap (StickerPlacement.timestamp p)}) (Object.stickers obj)}
        | otherwise = obj
      restampEffect e
        | member (ContinuousEffect.source e) = e {ContinuousEffect.timestamp = remap (ContinuousEffect.timestamp e)}
        | otherwise = e
   in gs {GameState.objects = Map.mapWithKey restampObject objects, GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap restampEffect effects}}

-- CR 613.7m over the permanents one instruction turns over: those CR 613.7g
-- restamps, ordered as `order` above orders them, and then the merged ones,
-- which take no stamp (Game.takesTurnStamp) and so are no part of the choice.
orderTurning :: [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
orderTurning oids = do
  gs <- State.get
  let (stamped, unstamped) = List.partition (\x -> Game.takesTurnStamp x gs) oids
  ordered <- order stamped
  pure (ordered <> unstamped)
