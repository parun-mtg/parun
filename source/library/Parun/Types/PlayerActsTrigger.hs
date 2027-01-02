{-# LANGUAGE Safe #-}

module Parun.Types.PlayerActsTrigger where

import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 603.2: which player's action fires the ability, read against CR 109.5's
-- "you", and how often a turn.
data PlayerActsTrigger = MkPlayerActsTrigger
  { acted :: PlayerActed.PlayerActed () PlayerRelation.PlayerRelation,
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | Which of the CountedAct's cards it asks for.
    cards :: ActedCards.ActedCards
  }
  deriving (Eq, Ord, Show)
