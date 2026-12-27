{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutPoint where

import qualified Numeric.Natural as Natural

-- | CR 733.2b: a place in a shortcut where a player has priority, before they
-- make the choice the shortcut gives them. Ordered as the game reaches them.
data ShortcutPoint = MkShortcutPoint
  { -- | Which repeat of the pass, from one.
    lap :: Natural.Natural,
    -- | How many of that repeat's steps come before it.
    step :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
