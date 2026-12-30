{-# LANGUAGE Safe #-}

module Parun.Types.LifeTrigger where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 603.2 over CR 119.3's gain or loss: which way, whose, on whose turn, per
-- occurrence or per batch (CR 603.2c), and how often it fires.
data LifeTrigger = MkLifeTrigger
  { direction :: LifeDirection.LifeDirection,
    player :: PlayerRelation.PlayerRelation,
    scope :: TurnScope.TurnScope,
    batching :: Batching.Batching,
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | What each admitted player's changes must total over the event group; Nothing for any.
    exactly :: Maybe Natural.Natural,
    -- | CR 119.4: the cause a loss must carry; Nothing means any.
    whichCause :: Maybe LifeLossCause.LifeLossCause,
    -- | CR 603.2: a state of the player, PlayerRef.Candidate, asked only as the event happens.
    playerWho :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
