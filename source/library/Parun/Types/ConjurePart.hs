{-# LANGUAGE Safe #-}

module Parun.Types.ConjurePart where

import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.Quantity as Quantity

-- | Further cards a Parun.Types.Conjure instruction conjures, all of them a
-- single action (CR 608.2f).
data ConjurePart card = MkConjurePart
  { quantity :: Quantity.Quantity,
    cards :: ConjureCards.ConjureCards card
  }
  deriving (Eq, Ord, Show)
