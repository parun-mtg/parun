{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.GraveyardCostDestination where

import qualified Data.Data as Data

-- | Where Parun.Types.MoveCardsFromGraveyard puts the cards it moves, and
-- Parun.Types.MoveThisFrom the card the cost is on.
data GraveyardCostDestination
  = -- | CR 406.2 / Headless Skaab: exile them.
    Exile
  | -- | CR 400.3 / Gurzigost: put them on the bottom of their owner's library.
    LibraryBottom
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
