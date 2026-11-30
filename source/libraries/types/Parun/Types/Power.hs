{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Power where

import qualified Data.Data as Data
import qualified Parun.Types.Quantity as Quantity

newtype Power = MkPower
  { unwrap :: Quantity.Quantity
  }
  deriving (Data.Data, Eq, Ord, Show)
