{-# LANGUAGE Safe #-}

-- CR 606.2's classification of an activated ability's cost: is it a loyalty
-- ability, and how much loyalty does each component move. Out of
-- Parun.Engine.Cost, the casing home for Parun.Types.CostComponent, because
-- Parun.Engine.Game and Parun.Engine.ManaAbility ask it and sit below Cost.
module Parun.Engine.Loyalty where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LoyaltyKind as LoyaltyKind

-- CR 606.2. Derived from the cost rather than stored on the ability: the rule is
-- about what a cost CONTAINS and not a rider a card prints.
isLoyaltyCost :: Cost.Cost Keyword.Type.Keyword -> Bool
isLoyaltyCost cost = Foldable.any isLoyaltyComponent (Cost.components cost)

-- Asked of the PRINTED cost, never of the total: an adjustment may itself add a
-- loyalty component (Carth the Lion), so a reading taken after CR 601.2f folded
-- it in would make every ability it touched a loyalty ability.
loyaltyKindOf :: Cost.Cost Keyword.Type.Keyword -> LoyaltyKind.LoyaltyKind
loyaltyKindOf cost = if isLoyaltyCost cost then LoyaltyKind.LoyaltyAbility else LoyaltyKind.NonLoyaltyAbility

-- CR 606.2 reads the symbol, not its number, so an unannounced [-X] is one too.
isLoyaltyComponent :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
isLoyaltyComponent component = component == CostComponent.RemoveLoyaltyFromThis (CostAmount.Announced Binding.variableX) || Maybe.isJust (loyaltyAmountOf component)

-- The SIGNED amount of loyalty a component moves (CR 606.4). An Integer and not a
-- Natural: CR 606.5's combining sums the two halves against each other.
loyaltyAmountOf :: CostComponent.CostComponent Keyword.Type.Keyword -> Maybe Integer
loyaltyAmountOf component = case component of
  CostComponent.AddLoyaltyToThis n -> Just (toInteger n)
  CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed n) -> Just (negate (toInteger n))
  -- Nothing until CR 601.2b substitutes it; `isLoyaltyComponent` classifies it
  -- all the same.
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  -- LOAD-BEARING: CR 606.4's loyalty symbol makes a loyalty ability, and removing
  -- a +1\/+1 counter is none. A Just here would ration the ability to once a turn
  -- (CR 606.3), gate it on the sorcery window and feed it to `combineLoyalty` (CR
  -- 606.5; data/scenarios/cost's
  -- cr-118-1-613-4c-the-cost-removes-the-1-1-counter-so-the-3-3-becomes-a-2-2-that-cannot-pay-again).
  CostComponent.RemoveCountersFromThis _ -> Nothing
  -- As above.
  CostComponent.RemoveCounters {} -> Nothing
  _ -> Nothing
