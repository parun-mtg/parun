{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Departure where

import qualified Data.Data as Data

data Departure
  = Lost
  | Conceded
  | Drew
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
