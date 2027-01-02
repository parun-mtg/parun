{-# LANGUAGE Safe #-}

module Parun.Types.Runner where

import qualified Parun.Types.Game as Game
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Result as Result

-- | What a resolution reaches of the code above Parun.Engine.Resolve in the
-- module graph, built by Parun.Engine.Stack.runnerAmid.
data Runner = MkRunner
  { -- | CR 730.1: play a subgame, for its result.
    subgame :: Game.Game Result.Result,
    -- | CR 608.1: resolve this spell now, within the resolution under way.
    resolveSpell :: ObjectId.ObjectId -> Game.Game ()
  }
