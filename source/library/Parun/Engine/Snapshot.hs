{-# LANGUAGE Safe #-}

-- One GameState's shared reads, taken once and handed to every question an
-- enumeration asks of it: the whole-board projection (#200, #716), the
-- off-battlefield one, the control-grant walk, the CR 101.2 prohibition sets a cost gate reads per
-- ability, and the CR 613.10 player rows. Answers nothing a fresh read would not, the board being a snapshot
-- of one state (Parun.Engine.Projection.projectGiven).
module Parun.Engine.Snapshot where

import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RowSource as RowSource

-- LAZY FIELDS: each is a thunk until a question forces it, so a caller that
-- asks no projection question pays for no projection. Built by `given`,
-- `whole` or `onDemand` only, which keep the derived fields agreeing with the
-- first two.
data Snapshot = MkSnapshot
  { -- Every object's characteristics, or empty to project each object on
    -- demand (Projection.projectGiven's fallback).
    projected :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics,
    -- Every object off the battlefield, each projected against one gather
    -- when first read (Projection.projectOffBoard, #6472).
    offBoard :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics,
    grants :: [Projection.ControlGrant],
    -- Projection.viewsOf's answer, read off `projected` for a permanent.
    views :: ObjectId.ObjectId -> Filter.View,
    -- CR 101.2: the permanents an effect in force says can't be sacrificed
    -- (ObjectRestriction.restricted of the whole battlefield).
    unsacrificeable :: Set.Set ObjectId.ObjectId,
    -- CR 702.122d / 702.196b: per keyword cost part, the permanents an effect
    -- in force says can't pay it (KeywordCostRestriction.prohibited of the
    -- whole battlefield), each set gathered when first read.
    cantPayKeywordCost :: Map.Map KeywordCostPart.KeywordCostPart (Set.Set ObjectId.ObjectId),
    -- CR 613.10: PlayerEffect.printedRows, walked once for every player's rows
    -- below and for the readers of the raw rows.
    printedPlayerRows :: [PlayerEffect.PrintedRow],
    -- CR 613.10 / 613.11: PlayerEffect.applying for each player still in the
    -- game, each gathered when first read.
    playerRows :: Map.Map PlayerId.PlayerId [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]
  }

-- The snapshot of `gs` over a board, off-battlefield map and grant list the
-- caller already took of that same `gs`.
given :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> Snapshot
given pcs offBoard_ grants_ gs = givenSettled (Projection.settleOf gs) pcs offBoard_ grants_ gs

-- `given` over a settle of the same `gs`, which its fresh views and player
-- rows share (CR 611.3a's "as long as" answers settled once per state).
givenSettled :: Projection.Settle -> Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> Snapshot
givenSettled settled pcs offBoard_ grants_ gs =
  let fresh = Projection.viewsOfSettled settled gs
      battlefield = Set.toList (GameState.battlefield gs)
      -- One view per projected object, each built when first read and then
      -- shared, so a pool every ability walks (a crew cost's) builds each
      -- view once per enumeration rather than once per ability (#6483).
      viewed = Map.Lazy.fromSet (\oid -> Projection.viewOfObjectGiven pcs grants_ oid gs) (Map.keysSet pcs)
      printed = PlayerEffect.printedRowsSettled settled gs
   in MkSnapshot
        { projected = pcs,
          offBoard = offBoard_,
          grants = grants_,
          views = \oid -> Maybe.fromMaybe (fresh oid) (Map.lookup oid viewed),
          unsacrificeable = ObjectRestriction.restricted RestrictedAction.Sacrifice battlefield gs,
          cantPayKeywordCost = Map.Lazy.fromSet (\part -> KeywordCostRestriction.prohibited part battlefield gs) (Set.fromList [minBound .. maxBound]),
          printedPlayerRows = printed,
          playerRows = Map.Lazy.fromList (fmap (\pid -> (pid, PlayerEffect.applyingGiven printed pid gs)) (Game.stillPlaying gs))
        }

-- The whole board projected at once: for a caller about to ask about most of
-- the battlefield.
whole :: GameState.GameState -> Snapshot
whole gs =
  let settled = Projection.settleOf gs
      (pcs, offBoard_) = Projection.projectBoardSettled settled gs
   in givenSettled settled pcs offBoard_ (Projection.controlGrants gs) gs

-- Each object projected only when asked about: for a caller asking about one
-- object, where projecting the rest would be waste.
onDemand :: GameState.GameState -> Snapshot
onDemand gs =
  let settled = Projection.settleOf gs
   in givenSettled settled Map.empty (snd (Projection.projectBoardSettled settled gs)) (Projection.controlGrants gs) gs

-- `pid`'s CR 613.10 / 613.11 player rows off the snapshot of `gs`, gathered on
-- the spot for a player it does not list.
playerRowsOf :: Snapshot -> PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]
playerRowsOf snapshot pid gs = Maybe.fromMaybe (PlayerEffect.applyingGiven (printedPlayerRows snapshot) pid gs) (Map.lookup pid (playerRows snapshot))
