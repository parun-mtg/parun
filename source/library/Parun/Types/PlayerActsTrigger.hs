{-# LANGUAGE Safe #-}

module Parun.Types.PlayerActsTrigger where

import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 603.2: which player's action fires the ability, read against CR 109.5's
-- "you", and how often a turn.
data PlayerActsTrigger = MkPlayerActsTrigger
  { acted :: PlayerActed.PlayerActed () PlayerRelation.PlayerRelation,
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | Whether one of the CountedAct's cards must be other than the ability's source.
    others :: Bool
  }
  deriving (Eq, Ord, Show)
