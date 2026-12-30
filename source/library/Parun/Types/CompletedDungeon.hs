{-# LANGUAGE Safe #-}

module Parun.Types.CompletedDungeon where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 309.7: has this player completed a dungeon with this name?
data CompletedDungeon = MkCompletedDungeon
  { player :: PlayerRef.PlayerRef,
    dungeon :: CardName.CardName
  }
  deriving (Eq, Ord, Show)
