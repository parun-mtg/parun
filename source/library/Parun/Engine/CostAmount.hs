{-# LANGUAGE Safe #-}

-- The CostAmount a cost component carries, and CR 601.2b's substitution of an
-- announced value into it: below Parun.Engine.Cost so that Parun.Engine.Mana,
-- which that module imports, can price a route at an announced count too.
module Parun.Engine.CostAmount where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Monoid as Monoid
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapPermanents as TapPermanents

-- CR 601.2b, over the components: X's mana half is
-- Parun.Engine.Cost.substituteX's.
substituteAnnounced :: SlotName.SlotName -> Natural.Natural -> Cost.Cost keyword -> Cost.Cost keyword
substituteAnnounced slot n cost =
  let fixAt amount = if amount == CostAmount.Announced slot then CostAmount.Fixed n else amount
      fixCriteria = Identity.runIdentity . traverseCriterionReads slot (const (Identity.Identity (Operand.Literal (toInteger n))))
   in cost {Cost.components = fmap (fixCriteria . Identity.runIdentity . traverseAmount (Identity.Identity . fixAt)) (Cost.components cost)}

-- CR 107.3a / 601.2b: every comparison a component's criteria make against the
-- value announced under this slot, as a traversal of the operand. Not one of
-- `traverseAmount`'s amounts: the variable stands in a Filter there, as
-- Operand.AmountInSlot, not as a CostAmount.
--
-- Unprinted: a cost criterion comparing a count of counters against the
-- announced value (a Filter.HasCounters AmountInSlot operand) would need an arm
-- here; no card prints one.
traverseCriterionReads :: (Applicative f) => SlotName.SlotName -> (Measures.Measures -> f Operand.Operand) -> CostComponent.CostComponent keyword -> f (CostComponent.CostComponent keyword)
traverseCriterionReads slot f =
  let filterReads predicate = case predicate of
        Filter.Measures measures | Measures.operand measures == Operand.AmountInSlot slot -> (\operand -> Filter.Measures measures {Measures.operand = operand}) <$> f measures
        _ -> Children.filterChildren (Children.descending filterReads) predicate
   in Children.costComponentChildren Children.costLeaves {Children.costFilter = filterReads}

criterionReads :: SlotName.SlotName -> CostComponent.CostComponent keyword -> [Measures.Measures]
criterionReads slot = Const.getConst . traverseCriterionReads slot (Const.Const . pure)

criterionReadsOfX :: CostComponent.CostComponent keyword -> [Measures.Measures]
criterionReadsOfX = criterionReads Binding.variableX

-- The CostAmount a component carries, as a traversal: the one place that knows
-- which components' amounts CR 107.3a's X can stand in, so Parun.Engine.Cost's
-- substituteX and componentHasVariable cannot disagree about it. A criterion's
-- X is `traverseCriterionReads`'.
--
-- EXHAUSTIVE with no wildcard: a new component owes an answer here.
traverseAmount :: (Applicative f) => (CostAmount.CostAmount -> f CostAmount.CostAmount) -> CostComponent.CostComponent keyword -> f (CostComponent.CostComponent keyword)
traverseAmount f component = case component of
  CostComponent.PayLife amount -> CostComponent.PayLife <$> f amount
  CostComponent.PayPlayerCounters kind amount -> CostComponent.PayPlayerCounters kind <$> f amount
  CostComponent.RemoveLoyaltyFromThis amount -> CostComponent.RemoveLoyaltyFromThis <$> f amount
  CostComponent.Blight blight -> (\amount -> CostComponent.Blight blight {BlightCost.amount = amount}) <$> f (BlightCost.amount blight)
  -- CR 701.67b.
  CostComponent.Waterbend amount -> CostComponent.Waterbend <$> f amount
  CostComponent.Sacrifice sacrifice -> (\count -> CostComponent.Sacrifice sacrifice {Sacrifice.count = count}) <$> traverseCount f (Sacrifice.count sacrifice)
  CostComponent.RemoveCounters remove -> (\amount -> CostComponent.RemoveCounters remove {CountersFromPermanents.count = amount}) <$> traverseCount f (CountersFromPermanents.count remove)
  CostComponent.PayComputedLife _ -> pure component
  CostComponent.TapThis -> pure component
  CostComponent.UntapThis -> pure component
  CostComponent.ExertThis -> pure component
  CostComponent.SacrificeThis -> pure component
  CostComponent.ReturnThis -> pure component
  CostComponent.TapForTotalPower {} -> pure component
  CostComponent.TapPermanents tap -> (\amount -> CostComponent.TapPermanents tap {TapPermanents.count = amount}) <$> f (TapPermanents.count tap)
  CostComponent.ReturnPermanents ret -> (\amount -> CostComponent.ReturnPermanents ret {ReturnPermanents.count = amount}) <$> f (ReturnPermanents.count ret)
  CostComponent.ExilePermanents {} -> pure component
  CostComponent.Unattach _ -> pure component
  CostComponent.DiscardCards discard -> (\count -> CostComponent.DiscardCards discard {DiscardCards.count = count}) <$> traverseCount f (DiscardCards.count discard)
  CostComponent.DiscardThis _ -> pure component
  CostComponent.RevealThis -> pure component
  CostComponent.PutCardFromHandOntoBattlefield _ -> pure component
  CostComponent.AddLoyaltyToThis _ -> pure component
  CostComponent.RemoveCountersFromThis counters -> (\amount -> CostComponent.RemoveCountersFromThis counters {CountersOnThis.count = amount}) <$> f (CountersOnThis.count counters)
  -- CR 107.3a, 701.63a.
  CostComponent.PutCountersOnThis counters -> (\amount -> CostComponent.PutCountersOnThis counters {CountersOnThis.count = amount}) <$> f (CountersOnThis.count counters)
  CostComponent.PutCountersOnPayer _ -> pure component
  -- CR 701.61a states no number.
  CostComponent.Forage _ -> pure component
  CostComponent.RollDie _ -> pure component
  CostComponent.FlipCoin -> pure component
  -- CR 702.174a's cost names no X.
  CostComponent.ChooseOpponent _ -> pure component
  CostComponent.PlayersAct _ -> pure component
  CostComponent.AddMana _ -> pure component
  CostComponent.GainControl _ -> pure component
  CostComponent.ChooseQuality _ -> pure component
  CostComponent.WaterbendInstead amounts -> CostComponent.WaterbendInstead <$> traverse f amounts
  CostComponent.InsteadOfMana _ -> pure component
  CostComponent.VariableAtLeast _ -> pure component
  CostComponent.VariableIs _ -> pure component
  CostComponent.OneInstruction _ -> pure component
  -- CR 601.2b: "any amount of mana".
  CostComponent.PayManaCostOf (ManaCostSource.Amount amount) -> CostComponent.PayManaCostOf . ManaCostSource.Amount <$> f amount
  CostComponent.PayManaCostOf _ -> pure component
  CostComponent.MoveThisFrom _ -> pure component
  CostComponent.MoveCardsFromGraveyard exile -> (\amount -> CostComponent.MoveCardsFromGraveyard exile {MoveCardsFromGraveyard.count = amount}) <$> traverseCount f (MoveCardsFromGraveyard.count exile)
  CostComponent.ExileMaterials {} -> pure component
  CostComponent.ExileTopFromGraveyard _ -> pure component
  CostComponent.PutExiledIntoGraveyard _ -> pure component
  -- CR 107.3f, 701.59a.
  CostComponent.CollectEvidence role amount -> CostComponent.CollectEvidence role <$> f amount
  -- CR 107.3a.
  CostComponent.ExileCardsTotalling exile -> (\amount -> CostComponent.ExileCardsTotalling exile {ExileCardsTotalling.threshold = amount}) <$> f (ExileCardsTotalling.threshold exile)
  -- CR 601.2f's computed amount, not CR 601.2b's X: fixComputed reads it once the
  -- targets exist.
  CostComponent.CollectEvidenceOfTargets -> pure component
  CostComponent.MoveCardsFromHand exile -> (\amount -> CostComponent.MoveCardsFromHand exile {MoveCardsFromHand.count = amount}) <$> f (MoveCardsFromHand.count exile)
  CostComponent.RevealCardsFromHand reveal -> (\amount -> CostComponent.RevealCardsFromHand reveal {CardsFromHand.count = amount}) <$> traverseCount f (CardsFromHand.count reveal)
  CostComponent.Behold _ -> pure component
  CostComponent.BeholdAndExile _ -> pure component
  CostComponent.MoveTopOfLibrary _ -> pure component
  CostComponent.RevealTopOfLibrary _ -> pure component
  CostComponent.DrawCard -> pure component
  CostComponent.RevealSecretChoice -> pure component
  CostComponent.UnstoreResult _ -> pure component
  CostComponent.GiveUpLandPlay -> pure component
  CostComponent.GiveFromOutsideTheGame _ -> pure component
  CostComponent.FromOutsideTheGame _ -> pure component

traverseCount :: (Applicative f) => (CostAmount.CostAmount -> f CostAmount.CostAmount) -> ObjectCount.ObjectCount -> f ObjectCount.ObjectCount
traverseCount f count = case count of
  ObjectCount.Exactly amount -> ObjectCount.Exactly <$> f amount
  ObjectCount.Every -> pure ObjectCount.Every

-- Parun.Engine.Cost.substituteX's predicate half, read off the same two
-- traversals.
componentHasVariable :: CostComponent.CostComponent keyword -> Bool
componentHasVariable component = Monoid.getAny (Const.getConst (traverseAmount (Const.Const . Monoid.Any . (== CostAmount.Announced Binding.variableX)) component)) || not (Foldable.null (criterionReadsOfX component))
