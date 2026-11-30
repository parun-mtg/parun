{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PlayerActsTrigger where

import qualified Data.Data as Data
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 603.2: which player's action fires the ability, read against CR 109.5's
-- "you", and how often a turn -- Matoya, Archon Elder's "whenever you scry",
-- Whispering Snitch's "whenever you surveil for the first time each turn".
data PlayerActsTrigger = MkPlayerActsTrigger
  { acted :: PlayerActed.PlayerActed PlayerRelation.PlayerRelation,
    frequency :: TriggerFrequency.TriggerFrequency
  }
  deriving (Data.Data, Eq, Ord, Show)
