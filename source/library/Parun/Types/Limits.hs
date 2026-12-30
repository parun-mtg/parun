{-# LANGUAGE Safe #-}

module Parun.Types.Limits where

import qualified Numeric.Natural as Natural

-- | How large a game may grow and how much of it one answer may play: host
-- limits the CR knows nothing of
-- (docs/decisions/what-a-game-does-at-a-host-limit.md).
data Limits = MkLimits
  { -- | The most objects, in every zone and on the stack, before only Pass is offered at priority.
    objects :: Natural.Natural,
    -- | The most times one shortcut may repeat a pass (CR 733.2a), 0 offering no shortcut.
    repeats :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | The limits every game is started with unless its host sets others.
standard :: Limits
standard = MkLimits {objects = 1000, repeats = 100}
