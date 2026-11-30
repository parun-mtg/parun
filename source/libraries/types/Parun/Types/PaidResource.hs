{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PaidResource where

import qualified Data.Data as Data

-- | What an Effect.PayAny's "pay any amount of" spends.
data PaidResource
  = -- | CR 107.14: energy counters (Harnessed Lightning).
    Energy
  | -- | CR 119.4: life (Maralen of the Mornsong Avatar).
    Life
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
