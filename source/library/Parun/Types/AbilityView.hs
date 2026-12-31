{-# LANGUAGE Safe #-}

module Parun.Types.AbilityView where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.StackedAbility as StackedAbility

-- | CR 113.7a / 602.2a: an ability on the stack as one seat sees it.
data AbilityView = MkAbilityView
  { -- | Its source; Nothing for an inherent trigger (CR 726.2) or one hidden from the seat.
    source :: Maybe ObjectId.ObjectId,
    -- | The name of a source hidden as the ability triggered (TriggerAudience.name), for its audience.
    hiddenSource :: Maybe CardName.CardName,
    -- | Which ability it is; Nothing for one hidden from the seat (TriggeredAbilitySource.audience).
    ability :: Maybe StackedAbility.StackedAbility
  }
  deriving (Eq, Show)
