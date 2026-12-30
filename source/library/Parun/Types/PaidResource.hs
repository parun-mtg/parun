{-# LANGUAGE Safe #-}

module Parun.Types.PaidResource where

import qualified Parun.Types.ManaCost as ManaCost

-- | What an Effect.PayAny's "pay any amount of" spends.
data PaidResource
  = -- | CR 107.14: energy counters.
    Energy
  | -- | CR 119.4: life.
    Life
  | -- | CR 107.4: mana, each unit paying this cost whole (Intrepid Adversary).
    Mana ManaCost.ManaCost
  deriving (Eq, Ord, Show)
