{-# LANGUAGE Safe #-}

module Parun.Types.Limits where

import qualified Numeric.Natural as Natural

-- | How large a game may grow before the engine stops it growing further, and
-- how much of it one answer may play: host limits the CR knows nothing of,
-- which keep a board small enough to play
-- (see docs/decisions/what-a-game-does-at-a-host-limit.md).
data Limits = MkLimits
  { -- | The most objects a game may hold, in every zone and on the stack,
    -- before a player with priority is offered only Pass
    -- (Parun.Engine.Limit.offered).
    objects :: Natural.Natural,
    -- | The most times one shortcut may repeat a pass (CR 733.2a), none
    -- offering no shortcut (Parun.Engine.Shortcut).
    repeats :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | The limits every game is started with unless its host sets others.
standard :: Limits
standard = MkLimits {objects = 1000, repeats = 100}
