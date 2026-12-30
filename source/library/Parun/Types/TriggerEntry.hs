{-# LANGUAGE Safe #-}

module Parun.Types.TriggerEntry where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 603.3b: one entry of the ordering choice, the part of a
-- Parun.Types.PendingTrigger the player being asked is shown.
--
-- `bindings` is absent, so a Soul Warden watching two creatures enter
-- contributes two equal entries. Equal entries need not be interchangeable:
-- Parun.Engine.Engine.orderInert tells them apart.
--
-- The ability's name is shown as written, so two granters' grants of one
-- ability stay equal here.
data TriggerEntry = MkTriggerEntry
  { source :: TriggerSource.TriggerSource,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
  }
  deriving (Eq, Ord, Show)
