{-# LANGUAGE Safe #-}

module Parun.Types.TurnOpening where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 500.12: the game as a turn began, TurnRegisters.asTurnBegan's record.
data TurnOpening = MkTurnOpening
  { -- | CR 502.1: every permanent and every card in a hand, phased-out
    -- permanents being none (CR 702.26b).
    objects :: Map.Map ObjectId.ObjectId LastKnown.LastKnown,
    -- | CR 119.1: each player's life total, a teammate's being the team's (CR
    -- 810.9a).
    lives :: Map.Map PlayerId.PlayerId Integer
  }
  deriving (Eq, Ord, Show)
