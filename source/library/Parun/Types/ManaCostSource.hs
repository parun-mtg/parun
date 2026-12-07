{-# LANGUAGE Safe #-}

module Parun.Types.ManaCostSource where

import qualified Parun.Types.Hop as Hop

-- | Whose mana cost a Parun.Types.CostComponent's PayManaCostOf pays, folded
-- into the cost's mana part by Parun.Engine.Cost.withManaCostsOf (CR 601.2f).
data ManaCostSource
  = -- | The object the cost is on, or its host (Merseine).
    OfObject Hop.Hop
  | -- | CR 601.2f / Back from the Brink: the card the same cost's MoveCardsFromGraveyard component moves.
    OfMovedCard
  deriving (Eq, Ord, Show)
