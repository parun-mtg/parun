{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossCause where

-- | CR 120.4c / 119.3: how a life loss came about, for a replacement that narrows by it.
--
-- Only damage's is Worship's to replace (its ruling, 2004-10-04).
data LifeLossCause
  = -- | CR 120.3a: lost to damage already dealt in full (CR 120.4c), so lifelink gains all of it.
    ByDamage
  | -- | CR 119.3 / 119.5: lost to an effect, one that sets, exchanges or redistributes totals too.
    ByEffect
  | -- | CR 119.4: the life a payment costs its payer (Parun.ReplacementSpec).
    ByPayment
  | -- | CR 729.1a: the life rule 729.1's ability costs a player, "from radiation" (Parun.RadSpec).
    ByRadiation
  deriving (Bounded, Enum, Eq, Ord, Show)
