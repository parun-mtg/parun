{-# LANGUAGE Safe #-}

module Parun.Types.ManaCostSource where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Hop as Hop

-- | What mana a Parun.Types.CostComponent's PayManaCostOf pays, folded into the
-- cost's mana part (CR 601.2f).
data ManaCostSource keyword
  = -- | The object the cost is on, or its host.
    OfObject Hop.Hop
  | -- | CR 601.2f: the card the same cost's MoveCardsFromGraveyard component moves.
    OfMovedCard
  | -- | CR 601.2f: this much mana of any type, as generic mana.
    Amount CostAmount.CostAmount
  | -- | CR 601.2f: one generic mana for each of these counters on the object the cost is on.
    PerCounterOnThis (CounterKind.CounterKind keyword)
  deriving (Eq, Ord, Show)
