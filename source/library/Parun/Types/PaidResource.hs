{-# LANGUAGE Safe #-}

module Parun.Types.PaidResource where

import qualified Parun.Types.Color as Color

-- | What an Effect.PayAny's "pay any amount of" spends.
data PaidResource
  = -- | CR 107.14: energy counters (Harnessed Lightning).
    Energy
  | -- | CR 119.4: life (Maralen of the Mornsong Avatar).
    Life
  | -- | CR 107.4: mana, each unit paying {1} (Liege of the Hollows) or, with a
    -- colour, that colour's symbol (Leyline Tyrant's {R}).
    Mana (Maybe Color.Color)
  deriving (Eq, Ord, Show)
