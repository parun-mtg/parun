{-# LANGUAGE Safe #-}

module Parun.Types.InherentTriggerSource where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 726.2 / CR 702.179d: a triggered ability the rulebook states without a
-- card to bear it (the monarch's pair, the speed increase), controlled by the
-- player baked in at trigger time.
data InherentTriggerSource = MkInherentTriggerSource
  { controller :: PlayerId.PlayerId,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
  }
  deriving (Eq, Ord, Show)
