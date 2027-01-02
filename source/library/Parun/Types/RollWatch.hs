{-# LANGUAGE Safe #-}

module Parun.Types.RollWatch where

import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RollTrigger as RollTrigger

-- | CR 610.4 / 706.2 (Ferris Wheel): one object phased out "until you roll" so.
data RollWatch = MkRollWatch
  { -- | The effect's controller, CR 109.5's "you", fixed as the effect began.
    controller :: PlayerId.PlayerId,
    roll :: RollTrigger.RollTrigger,
    -- | The event group of the first such roll since then (CR 610.4d), if any.
    due :: Maybe EventGroup.EventGroup
  }
  deriving (Eq, Ord, Show)
