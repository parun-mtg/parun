{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Color where

import qualified Data.Data as Data

-- | CR 105.1: there are five colors. Closed and finite -- this enumeration is
-- complete and will never grow.
data Color
  = White
  | Blue
  | Black
  | Red
  | Green
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
