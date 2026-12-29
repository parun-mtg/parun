{-# LANGUAGE Safe #-}

module Parun.Types.LifeLoss where

import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's LoseLife arm: "these players, this
-- many", plus CR 119.3's classification of where the loss came from.
--
-- The cause is a CLASSIFICATION rather than an effect's identity, which is why
-- the rules core may read it. No printing in data\/cards\/ states it;
-- Parun.Engine.Rad sets it for CR 729.1a.
data LifeLoss = MkLifeLoss
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    -- | CR 119.3 for anything a card prints; CR 729.1a for rule 729.1's ability.
    cause :: LifeLossCause.LifeLossCause,
    -- | Where to record how much life was ACTUALLY lost, summed over every
    -- player this instruction named, for a later effect of the same
    -- resolution to read as Quantity.InSlot (CR 702.101a). The SETTLED total
    -- and not the amount named, since CR 614.1 lets a replacement effect
    -- change or stop a loss.
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
