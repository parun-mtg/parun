{-# LANGUAGE Safe #-}

module Parun.Types.CostDestination where

-- | Where a cost moving cards puts them: Parun.Types.MoveCardsFromGraveyard's
-- and Parun.Types.MoveCardsFromHand's cards, and Parun.Types.MoveThisFrom's
-- object.
data CostDestination
  = -- | CR 406.2 / Headless Skaab: exile them.
    Exile
  | -- | CR 400.3 / Gurzigost: put them on the bottom of their owner's library.
    LibraryBottom
  | -- | CR 400.3 / Leashling: put them on top of their owner's library.
    LibraryTop
  | -- | CR 400.3 / Harvest Wurm: put them into their owner's hand.
    Hand
  deriving (Bounded, Enum, Eq, Ord, Show)
