{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.BeginningStep where

import qualified Data.Data as Data

data BeginningStep
  = Untap
  | Upkeep
  | DrawStep
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
