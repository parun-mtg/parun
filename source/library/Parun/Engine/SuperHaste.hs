{-# LANGUAGE Safe #-}

-- Keyword.SuperHaste's special action, which no CR rule states:
-- Rocket-Powered Turbo Slug's reminder text does. What it does is
-- Parun.Engine.Resolve.Effect.runSuperHaste's, this module being below it.
module Parun.Engine.SuperHaste where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- "During your declare attackers step", whoever attacked in it: attackers are
-- declared before anyone has priority there (CR 508.2), and legalActions is
-- asked only of its holder. Nothing is paid now.
--
-- Read through the projection (CR 613.1f), an effect granting the keyword in the
-- hand. `offBoard` is Parun.Engine.Foretell.foretellCostsOf's.
canEnter :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canEnter offBoard pid oid gs =
  Turn.hasTurnRunning gs pid
    && TurnRegisters.phase (GameState.turn gs) == Phase.Combat CombatStep.DeclareAttackers
    && Foldable.elem oid (Game.zoneMembers Zone.Hand pid gs)
    && Map.member Keyword.SuperHaste (PC.keywords (Projection.projectEachGiven offBoard oid gs))

enterable :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
enterable offBoard pid gs = filter (\oid -> canEnter offBoard pid oid gs) (Game.zoneMembers Zone.Hand pid gs)
