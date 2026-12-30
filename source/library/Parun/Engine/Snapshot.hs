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
import qualified Parun.Engine.ActivationProhibition as ActivationProhibition
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.ActivationProhibition as ActivationProhibition.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.TextWord as TextWord

-- LAZY FIELDS: each is a thunk until a question forces it, so a caller that
-- asks no projection question pays for no projection. Built by `given`,
-- `whole` or `each` only, so the derived fields agree with `state`; `withState`
-- is the one way to part them.
data Snapshot = MkSnapshot
  { -- The state the rest was read off. Never stored in one itself.
    state :: GameState.GameState,
    -- Every permanent's characteristics, each perhaps a thunk (`each`) but none
    -- left out: Mana.sweepGiven walks this map and takes a missing key for no
    -- permanent.
    projected :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics,
    -- Every object off the battlefield, each projected against one gather
    -- when first read (Projection.projectOffBoard, #6472).
    offBoard :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics,
    grants :: [Projection.ControlGrant],
    -- Projection.viewsOf's answer, read off `projected` for a permanent.
    views :: ObjectId.ObjectId -> Filter.View,
    -- CR 101.2: the permanents an effect in force says can't be sacrificed
    -- (ObjectRestriction.unsacrificeable of the whole battlefield).
    unsacrificeable :: Set.Set ObjectId.ObjectId,
    -- CR 702.122d / 702.196b: per keyword cost part, the permanents an effect
    -- in force says can't pay it (KeywordCostRestriction.prohibited of the
    -- whole battlefield), each set gathered when first read.
    cantPayKeywordCost :: Map.Map KeywordCostPart.KeywordCostPart (Set.Set ObjectId.ObjectId),
    -- CR 602.5: the activation prohibitions in force
    -- (ActivationProhibition.gathered).
    activationProhibitions :: [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.Type.ActivationProhibition)],
    -- CR 613.10: PlayerEffect.printedRows, walked once for every player's rows
    -- below and for the readers of the raw rows.
    printedPlayerRows :: [PlayerEffect.PrintedRow],
    -- CR 613.10 / 613.11: PlayerEffect.applying for each player still in the
    -- game, each gathered when first read.
    playerRows :: Map.Map PlayerId.PlayerId [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]
  }

-- The snapshot of `gs` over a board, off-battlefield map and grant list the
-- caller already took of that same `gs`, or of the board CR 601.2a's move makes
-- of it (Parun.Engine.Cast.castSnapshot).
given :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> Snapshot
given pcs offBoard_ grants_ gs =
  let fresh = Projection.viewsOf gs
      battlefield = Set.toList (GameState.battlefield gs)
      -- One view per projected object, each built when first read and then
      -- shared, so a pool every ability walks (a crew cost's) builds each
      -- view once per enumeration rather than once per ability (#6483).
      viewed = Map.Lazy.fromSet (\oid -> Projection.viewOfObjectGiven pcs grants_ oid gs) (Map.keysSet pcs)
      printed = PlayerEffect.printedRows gs
   in MkSnapshot
        { state = gs,
          projected = pcs,
          offBoard = offBoard_,
          grants = grants_,
          views = \oid -> Maybe.fromMaybe (fresh oid) (Map.lookup oid viewed),
          unsacrificeable = ObjectRestriction.unsacrificeable battlefield gs,
          cantPayKeywordCost = Map.Lazy.fromSet (\part -> KeywordCostRestriction.prohibited part battlefield gs) (Set.fromList [minBound .. maxBound]),
          activationProhibitions = ActivationProhibition.gathered gs,
          printedPlayerRows = printed,
          playerRows = Map.Lazy.fromList (fmap (\pid -> (pid, PlayerEffect.applyingGiven printed pid gs)) (Game.stillPlaying gs))
        }

-- The whole board projected at once: for a caller about to ask about most of
-- the battlefield.
whole :: GameState.GameState -> Snapshot
whole gs = let (pcs, offBoard_) = Projection.projectBoard gs in given pcs offBoard_ (Projection.controlGrants gs) gs

-- `whole`, each permanent projected when first read and then kept: for a caller
-- that may ask about few of them, one alone included, or about one often.
each :: GameState.GameState -> Snapshot
each gs = let (pcs, offBoard_) = Projection.projectEach gs in given pcs offBoard_ (Projection.controlGrants gs) gs

-- This snapshot asked about `gs`, every derived field left as the state it was
-- taken of answers. The caller says why the two may be mixed.
withState :: GameState.GameState -> Snapshot -> Snapshot
withState gs snapshot = snapshot {state = gs}

-- `pid`'s CR 613.10 / 613.11 player rows, gathered on the spot for a player the
-- snapshot does not list.
playerRowsOf :: Snapshot -> PlayerId.PlayerId -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]
playerRowsOf snapshot pid = Maybe.fromMaybe (PlayerEffect.applyingGiven (printedPlayerRows snapshot) pid (state snapshot)) (Map.lookup pid (playerRows snapshot))
