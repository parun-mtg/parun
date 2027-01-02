{-# LANGUAGE Safe #-}

module Parun.Types.LevelUp where

import qualified Parun.Types.Cost as Cost

-- | The payload of Parun.Types.Keyword's LevelUp arm: CR 702.87a's "Level up
-- [cost]".
data LevelUp keyword = MkLevelUp
  { cost :: Cost.Cost keyword,
    -- | CR 702.61a: whether its ability has split second on the stack ("split second level up").
    splitSecond :: Bool
  }
  deriving (Eq, Ord, Show)
