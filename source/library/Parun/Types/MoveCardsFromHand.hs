{-# LANGUAGE Safe #-}

module Parun.Types.MoveCardsFromHand where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.CostComponent's MoveCardsFromHand arm: exactly
-- this many cards the payer chooses from their own hand among the ones the
-- Filter admits, exiled (Cadaverous Bloom) or put on top of their library
-- (Leashling). March of Wretched Sorrow's "any number" is the announced count
-- (CR 601.2b).
--
-- Not Parun.Types.CardsFromHand, RevealCardsFromHand's payload: that one's
-- sharing is unprinted on a move, and a reveal has no destination.
data MoveCardsFromHand keyword = MkMoveCardsFromHand
  { count :: CostAmount.CostAmount,
    whichCards :: Filter.Filter keyword,
    destination :: CostDestination.CostDestination
  }
  deriving (Eq, Ord, Show)
