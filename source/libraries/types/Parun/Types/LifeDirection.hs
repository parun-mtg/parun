{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.LifeDirection where

import qualified Data.Data as Data

-- | CR 119.3: which way a life total moved. Not a Bool, for
-- Parun.Types.CostDirection's reason.
data LifeDirection
  = -- | "Gained life" (Angelic Accord).
    Gained
  | -- | "Lost life" (First Response), damage included (CR 120.3a).
    Lost
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
