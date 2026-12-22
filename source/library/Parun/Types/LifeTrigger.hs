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

-- | CR 603.2 over CR 119.3's gain or loss: which way, whose counts, on whose
-- turn, per occurrence or per batch (CR 603.2c), how often it fires, and the
-- exact amount a player's change must total over the event's group, and what
-- must have caused a loss.
data LifeTrigger = MkLifeTrigger
  { direction :: LifeDirection.LifeDirection,
    player :: PlayerRelation.PlayerRelation,
    scope :: TurnScope.TurnScope,
    batching :: Batching.Batching,
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | "Each lose exactly 1 life": the amount each admitted player's changes
    -- that way must total over the whole event group, Nothing for any amount.
    exactly :: Maybe Natural.Natural,
    -- | CR 119.4's "whenever you pay life" (Font of Agonies): the cause a loss
    -- must carry, Parun.Types.LifeLossPattern's whichCause convention.
    whichCause :: Maybe LifeLossCause.LifeLossCause,
    -- | "Whenever an opponent WHO CONTROLS ..." (Wedding Ring): a state of the
    -- player, read as PlayerRef.Candidate, asked as the event happens and never
    -- re-checked (CR 603.2, not CR 603.4). Nothing for any player.
    playerWho :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
