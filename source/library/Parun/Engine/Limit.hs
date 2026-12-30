{-# LANGUAGE Safe #-}

module Parun.Engine.Limit where

import qualified Data.Map.Strict as Map
import qualified Parun.Extra.Int as Int
import qualified Parun.Types.Action as Action
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.MatchScope as MatchScope

-- | Whether the game holds as many objects as its host's limit allows. Map.size
-- is constant-time, so asking at every priority grant costs nothing.
reached :: GameState.GameState -> Bool
reached gs = Int.toNaturalSaturating (Map.size (GameState.objects gs)) >= Limits.objects (MatchScope.limits (GameState.match gs))

-- | A priority menu as the host's limits leave it: Pass alone once the game has
-- `reached` its object limit, which refuses an action before it starts rather
-- than stopping one halfway
-- (docs/decisions/what-a-game-does-at-a-host-limit.md; Parun.LimitSpec's "a
-- player at the object limit is offered only Pass, so a loop they would repeat
-- forever stops there"). Carries whether the menu offers anything beyond Pass.
offered :: GameState.GameState -> ([Action.Action], Bool) -> ([Action.Action], Bool)
offered gs menu@(actions, _) = if reached gs then (filter (== Action.Pass) actions, False) else menu

-- | A game under these limits rather than the ones it was built with.
under :: Limits.Limits -> GameState.GameState -> GameState.GameState
under limits gs = gs {GameState.match = (GameState.match gs) {MatchScope.limits = limits}}
