{-# LANGUAGE Safe #-}

module Parun.Types.TriggeredAbilitySource where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 603.3: a triggered ability on the stack. The ability travels with the
-- object, so it resolves even if the source leaves (CR 113.7a).
data TriggeredAbilitySource = MkTriggeredAbilitySource
  { source :: ObjectId.ObjectId,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    -- | CR 603.7a / CR 701.27g: when this delayed ability was created; Nothing for any other.
    createdAt :: Maybe Timestamp.Timestamp,
    -- | CR 113.7a / 603.7: the delayed abilities the source's text declared, as this triggered.
    delayed :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 607.5: the acquisition the ability came with, as put on the stack; Own if delayed.
    acquisition :: Acquisition.Acquisition,
    -- | CR 612.1: `ability` before a text change, if any, which per-turn memories are keyed by.
    printed :: !(Maybe (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))),
    -- | Who is shown the ability, where its source was hidden as it triggered; Nothing for every seat.
    audience :: !(Maybe TriggerAudience.TriggerAudience)
  }
  deriving (Eq, Ord, Show)
