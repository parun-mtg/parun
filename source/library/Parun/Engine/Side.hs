{-# LANGUAGE Safe #-}

-- Problematic Volcano's sides, which no rule defines: a creature is to the left
-- or right of one permanent, or to neither side of it. Kept on the creature
-- (Object.sides), by the permanent's id, so CR 400.7 ends the mark when either
-- leaves and a second Volcano has sides of its own (its ruling). Which creatures
-- get one: docs/decisions/which-creatures-problematic-volcano-gives-a-side.md.
module Parun.Engine.Side where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt

-- | This player puts the creature to one side of the permanent, replacing the
-- side it was on. Stamped as it is answered, so a player choosing later sees it
-- (the ruling). A permanent off the battlefield has no sides to ask about.
choose :: ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
choose permanent pid creature = do
  gs <- State.get
  Monad.when (Set.member permanent (GameState.battlefield gs)) $ do
    side <- Game.choose (Prompt.ChooseSide (Decide.deciderFor pid gs) pid creature permanent)
    State.modify' $ \g ->
      g {GameState.objects = Map.adjust (\o -> o {Object.sides = Map.insert permanent side (Object.sides o)}) creature (GameState.objects g)}
