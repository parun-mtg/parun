{-# LANGUAGE Safe #-}

module Parun.Types.CardTally where

import qualified Parun.Types.Color as Color

-- | What a threshold cost measures of the objects it exiles together
-- (Parun.Types.ExileCardsTotalling).
data CardTally
  = -- | CR 202.3: each card's mana value.
    ManaValue
  | -- | CR 202.1 / 107.4: this colour's mana symbols in each card's cost, a hybrid counting once.
    ManaSymbolsOf Color.Color
  | -- | CR 205.2a: the distinct card types among them.
    CardTypes
  deriving (Eq, Ord, Show)
