{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.EndingStep where

import qualified Data.Data as Data

data EndingStep
  = EndStep
  | Cleanup
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
