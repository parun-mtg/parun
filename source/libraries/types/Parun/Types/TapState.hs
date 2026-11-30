{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.TapState where

import qualified Data.Data as Data

data TapState
  = Untapped
  | Tapped
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
