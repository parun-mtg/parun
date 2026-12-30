{-# LANGUAGE Safe #-}

module Parun.Types.LifeLoss where

import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | CR 119.3: which players lose how much life, and where the loss came from.
data LifeLoss = MkLifeLoss
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    -- | CR 119.3 for anything a card prints; CR 729.1a for rule 729.1's ability.
    cause :: LifeLossCause.LifeLossCause,
    -- | The slot for the life actually lost, summed over every player, after CR 614.1's changes.
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
