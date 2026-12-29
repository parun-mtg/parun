{-# LANGUAGE Safe #-}

-- CR 701.15: goad, the keyword action that makes a creature attack, and attack
-- somebody other than the player who goaded it, until that player's next turn.
--
-- Its whole meaning is two CR 508.1d REQUIREMENTS (CR 701.15b, 701.15c) and no
-- CR 508.1c restriction, so nothing here forbids a declaration:
-- Parun.Engine.AttackRequirement instantiates them and
-- Parun.Engine.Combat.attackCeilingGiven maximizes them, which lets "if able"
-- leave one unmet.
--
-- This is CR 613.11's axis rather than the layer system's. The one-shot goad
-- never reaches Parun.Engine.Projection; a continuous effect's goad
-- (Modification.Goaded) rides its rules layer, after every characteristic.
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

-- CR 701.15a: goad this permanent until `until_`'s next turn. `until_` is the
-- controller of the goading spell or ability (CR 109.5), resolved once here,
-- since the sweep that ends this has no resolution left to read it off.
--
-- An ADDITION to whatever is already there: several players may goad one
-- creature (CR 701.15c), and the same player again does nothing (CR 701.15d). A
-- no-op for an id naming nothing.
goad :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
goad until_ oid gs =
  gs
    { GameState.objects =
        Map.adjust
          (\o -> o {Object.goadedBy = Set.insert until_ (Object.goadedBy o)})
          oid
          (GameState.objects gs)
    }

-- This permanent is no longer goaded (Serene Sleuth), whoever goaded it: the
-- one-shot goads go, and so does its place in every goad a resolution stored,
-- whose other creatures keep theirs. A static ability's goad (Bloodthirsty
-- Blade) is not stored and applies again at once, CR 611.3a:
-- docs/decisions/what-no-longer-goaded-ends.md.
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

-- Who has goaded this permanent? The SEATS and not merely a yes: a creature two
-- players have goaded owes two exclusions (CR 701.15b).
--
-- Two carriers: the one-shot goad above, and a continuous effect's
-- Modification.Goaded, which the projection folds into PC.goadedBy. CR 701.15d
-- makes a seat on both one goader.
goadedBy :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
goadedBy oid gs = case Map.lookup oid (GameState.objects gs) of
  Nothing -> Set.empty
  Just o -> Set.union (Object.goadedBy o) (PC.goadedBy (Projection.project oid gs))
