{-# LANGUAGE Safe #-}

module Parun.Types.CountedAct where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId

-- | The payload of Parun.Types.GameEvent's CountedAct arm: a
-- Parun.Types.PlayerAction performed for a number, which a trigger binds as
-- its event amount. CR 701.57b's discover, with its N; CR 701.22a's scry that
-- put cards on the bottom, with how many; CR 701.30b's clash, with 1 for a
-- win (CR 701.30d); CR 706.1's numbered roll, with its highest result.
data CountedAct = MkCountedAct
  { action :: PlayerAction.PlayerAction,
    player :: PlayerId.PlayerId,
    value :: Natural.Natural,
    -- | CR 706.2: every kept result of a roll added up; Nothing for any other
    -- act.
    total :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
