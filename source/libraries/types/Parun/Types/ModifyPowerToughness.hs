{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ModifyPowerToughness where

import qualified Data.Data as Data
import qualified Parun.Types.Quantity as Quantity

-- | The payload of Parun.Types.Modification's ModifyPowerToughness arm (#1305):
-- layer 7c's signed deltas, Giant Growth's +3/+3.
data ModifyPowerToughness = MkModifyPowerToughness
  { power :: Quantity.Quantity,
    toughness :: Quantity.Quantity
  }
  deriving (Data.Data, Eq, Ord, Show)
