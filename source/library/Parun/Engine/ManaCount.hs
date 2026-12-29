{-# LANGUAGE Safe #-}

-- CR 106.4: the one place a Parun.Types.ManaCount is interpreted. The ViewOf is
-- here only to resolve the PlayerRef (CR 613.1b's layer-2 controller).
module Parun.Engine.ManaCount where

import qualified Data.Foldable as Foldable
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaUnit as ManaUnit

-- Nothing when the PlayerRef cannot be resolved.
--
-- Read STRAIGHT OFF GameState.manaPool, never off a stored copy: a mana ability
-- resolves without the stack (CR 605.3b), so the pool moves with no state-based
-- action and no priority pass in between.
evaluate :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ManaCount.ManaCount -> Maybe Integer
evaluate viewOf context gs count = fmap (toInteger . Foldable.length) (units viewOf context gs count)

-- | The surviving units themselves, in pool order: what evaluate counts, and
-- what Parun.Types.ManaProduction.Pooled copies the types of (CR 701.10f).
units :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ManaCount.ManaCount -> Maybe [ManaUnit.ManaUnit]
units viewOf context gs count = do
  -- CR 106.4 attaches a pool to a player, so the same PlayerRef reading a
  -- Scope.InZone uses answers WHOSE pool -- one resolution of the reference for
  -- both, which is what keeps the two from disagreeing.
  pids <- Count.playersFor viewOf context gs (ManaCount.player count)
  pure (Foldable.concatMap (filter (ManaFilter.matches (ManaCount.filter count)) . Mana.unwrap . (\x -> Game.poolOf x gs)) pids)
