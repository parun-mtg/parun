{-# LANGUAGE Safe #-}

module Parun.Types.StatedFlip where

import qualified Parun.Types.CoinFace as CoinFace

-- | CR 705.3: what an effect states about a coin flip this player flips. A card
-- stating only one half leaves the other field inert.
data StatedFlip = MkStatedFlip
  { -- | CR 705.3: the face to use instead of the one the coin came up; Nothing lets the flip stand.
    face :: Maybe CoinFace.CoinFace,
    -- | CR 705.3: the player wins the flip, even one no player could otherwise win (CR 705.2).
    wins :: Bool,
    -- | Only the turn's first instruction to flip, all its coins included.
    --
    -- (data/scenarios/coin's "a statement spent on an instruction")
    firstEachTurn :: Bool
  }
  deriving (Eq, Ord, Show)
