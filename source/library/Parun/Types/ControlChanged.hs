{-# LANGUAGE Safe #-}

module Parun.Types.ControlChanged where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 613.1b: a permanent's controller changed -- the permanent, who controlled
-- it when the game last looked, and who controls it now.

-- The two players always differ (Parun.Engine.Event.Record.sampleControl).
data ControlChanged = MkControlChanged
  { object :: ObjectId.ObjectId,
    before :: PlayerId.PlayerId,
    after :: PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
