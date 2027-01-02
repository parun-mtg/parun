{-# LANGUAGE Safe #-}

-- CR 701.15: goad. Its whole meaning is two CR 508.1d REQUIREMENTS (CR 701.15b,
-- 701.15c) and no CR 508.1c restriction, so nothing here forbids a declaration.
module Parun.Engine.Goad where

import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.StoredEffects as StoredEffects

-- CR 701.15a. `until_` is the controller of the goading spell or ability (CR
-- 109.5), resolved once here, since the sweep that ends this has no resolution
-- left to read it off. An ADDITION to whatever is already there (CR 701.15c).
goad :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
goad until_ oid gs =
  gs
    { GameState.objects =
        Map.adjust
          (\o -> o {Object.goadedBy = Set.insert until_ (Object.goadedBy o)})
          oid
          (GameState.objects gs)
    }

-- CR 101.2: can an instruction goad this permanent (Modification.CantBeGoaded)?
-- Asked before anything is marked, so one goaded already stays goaded.
goadable :: GameState.GameState -> ObjectId.ObjectId -> Bool
goadable gs oid = not (PC.cantBeGoaded (Projection.project oid gs))

-- This permanent is no longer goaded, whoever goaded it: the one-shot goads go,
-- and so does its place in every goad a resolution stored, whose other creatures
-- keep theirs. A static ability's goad is not stored and applies again at once,
-- CR 611.3a: docs/decisions/what-no-longer-goaded-ends.md.
--
-- Unprinted: a stored goad over a live class (Affected.Matching) would stay; no
-- resolution goads "creatures" for a duration.
ungoad :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
ungoad oid gs =
  let stored = GameState.stored gs
      strip eff = case ContinuousEffect.modification eff of
        Modification.Goaded _ -> Carry.unname oid eff
        _ -> Just eff
   in gs
        { GameState.objects = Map.adjust (\o -> o {Object.goadedBy = Set.empty}) oid (GameState.objects gs),
          GameState.stored = stored {StoredEffects.continuousEffects = Maybe.mapMaybe strip (StoredEffects.continuousEffects stored)}
        }

-- The SEATS and not merely a yes: a creature two players have goaded owes two
-- exclusions (CR 701.15b). Two carriers: the one-shot goad above, and a
-- continuous effect's Modification.Goaded, which the projection folds into
-- PC.goadedBy.
goadedBy :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
goadedBy oid gs = case Map.lookup oid (GameState.objects gs) of
  Nothing -> Set.empty
  Just o -> Set.union (Object.goadedBy o) (PC.goadedBy (Projection.project oid gs))
