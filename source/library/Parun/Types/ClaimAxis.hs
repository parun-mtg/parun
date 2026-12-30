{-# LANGUAGE Safe #-}

module Parun.Types.ClaimAxis where

import qualified Parun.Types.Zone as Zone

-- | Which resource a Parun.Types.Claim contends for. Claims on different axes
-- never contend, so one creature may be tapped and then sacrificed for the same
-- cost (CR 601.2h).
data ClaimAxis
  = -- | The objects of one zone that a payment takes out of it (CR 701.21a, CR 601.2f, CR 406.2).
    Removal Zone.Zone
  | -- | Untapped permanents, which a tapping spends without moving them (CR 601.2f, CR 118.3).
    Tapping
  | -- | Tapped permanents, which an untap as a cost spends without moving them (CR 701.26b).
    Untapping
  | -- | Attached permanents, which an unattach as a cost spends without moving them (CR 701.3d).
    Unattaching
  | -- | Permanents a gain of control as a cost takes, spent without moving them (CR 613.1b).
    Controlling
  | -- | The objects a payment needs still there and spends nothing of (CR 601.2h).
    Staying
  deriving (Eq, Ord, Show)
