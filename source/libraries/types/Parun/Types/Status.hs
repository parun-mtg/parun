{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Status where

import qualified Data.Data as Data
import qualified Parun.Types.Departure as Departure

data Status
  = Playing
  | Departed Departure.Departure
  deriving (Data.Data, Eq, Ord, Show)
