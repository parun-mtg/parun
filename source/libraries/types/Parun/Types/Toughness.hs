{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Toughness where

import qualified Data.Data as Data
import qualified Parun.Types.Quantity as Quantity

newtype Toughness = MkToughness
  { unwrap :: Quantity.Quantity
  }
  deriving (Data.Data, Eq, Ord, Show)
