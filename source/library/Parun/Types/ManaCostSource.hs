{-# LANGUAGE Safe #-}

module Parun.Types.ManaCostSource where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Hop as Hop

-- | What mana a Parun.Types.CostComponent's PayManaCostOf pays, folded into the
-- cost's mana part by Parun.Engine.Cost.withManaCostsOf, or, for an announced
-- amount, Parun.Engine.Cost.substituteCounts (CR 601.2f).
data ManaCostSource keyword
  = -- | The object the cost is on, or its host (Merseine).
    OfObject Hop.Hop
  | -- | CR 601.2f / Back from the Brink: the card the same cost's MoveCardsFromGraveyard component moves.
    OfMovedCard
  | -- | CR 601.2f / Chorus of the Conclave: this much mana of any type, as generic mana.
    Amount CostAmount.CostAmount
  | -- | CR 601.2f / Skeleton Scavengers: one generic mana for each counter of
    -- this kind on the object the cost is on, counted as the total cost is
    -- determined.
    PerCounterOnThis (CounterKind.CounterKind keyword)
  deriving (Eq, Ord, Show)
