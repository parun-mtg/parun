{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PlaneswalkAway where

import qualified Data.Data as Data

-- | CR 701.31d: which face-up cards a planeswalk walks away from.
data PlaneswalkAway
  = -- | CR 701.31b: every face-up plane and phenomenon card.
    FromEveryCard
  | -- | Norn's Seedcore's "except don't planeswalk away from any plane": the
    -- face-up phenomena only.
    FromPhenomenaOnly
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
