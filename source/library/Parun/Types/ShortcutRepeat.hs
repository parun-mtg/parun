{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutRepeat where

import qualified Numeric.Natural as Natural

-- | CR 733.2a: a shortcut as its player proposes it.
data ShortcutRepeat = MkShortcutRepeat
  { -- | Which of the passes offered, from zero.
    pass :: Natural.Natural,
    times :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
