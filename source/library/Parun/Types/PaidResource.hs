{-# LANGUAGE Safe #-}

module Parun.Types.PaidResource where

import qualified Parun.Types.ManaCost as ManaCost

-- | What an Effect.PayAny's "pay any amount of" spends.
data PaidResource
  = -- | CR 107.14: energy counters (Harnessed Lightning).
    Energy
  | -- | CR 119.4: life (Maralen of the Mornsong Avatar).
    Life
  | -- | CR 107.4: mana, each unit paying this cost whole: Liege of the
    -- Hollows' {1}, Leyline Tyrant's {R}, Intrepid Adversary's {1}{W}.
    Mana ManaCost.ManaCost
  deriving (Eq, Ord, Show)
