{-# LANGUAGE Safe #-}

module Parun.Types.PlaySubgame where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PlaySubgame arm (CR 730.1).
data PlaySubgame = MkPlaySubgame
  { -- | Where the winner is bound; nothing is for a draw (CR 730.1b).
    winner :: SlotName.SlotName,
    -- | The life total each player starts it at; Nothing is the game's own (CR 103.4).
    startingLife :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
