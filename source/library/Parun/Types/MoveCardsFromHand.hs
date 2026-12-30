{-# LANGUAGE Safe #-}

module Parun.Types.MoveCardsFromHand where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter

-- | Exactly this many matching cards the payer chooses from their own hand,
-- exiled or put on top of their library. "Any number" is the announced count
-- (CR 601.2b).
data MoveCardsFromHand keyword = MkMoveCardsFromHand
  { count :: CostAmount.CostAmount,
    whichCards :: Filter.Filter keyword,
    destination :: CostDestination.CostDestination
  }
  deriving (Eq, Ord, Show)
