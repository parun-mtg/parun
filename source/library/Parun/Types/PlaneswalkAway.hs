{-# LANGUAGE Safe #-}

module Parun.Types.PlaneswalkAway where

-- | CR 701.31d: which face-up cards a planeswalk walks away from.
data PlaneswalkAway
  = -- | CR 701.31b: every face-up plane and phenomenon card.
    FromEveryCard
  | -- | "Except don't planeswalk away from any plane": face-up phenomena only (Norn's Seedcore).
    FromPhenomenaOnly
  deriving (Bounded, Enum, Eq, Ord, Show)
