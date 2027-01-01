{-# LANGUAGE Safe #-}

module Parun.Codec.AlternativeCostSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AlternativeCost as AlternativeCost
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.WhichTurn as WhichTurn

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AlternativeCost" $ do
  -- CR 118.9's ordinary case, Fireblast's: no condition, so the key is omitted.
  Spec.it s "an unconditioned alternative omits the condition key" $
    CommonSpec.assertCodec
      s
      AlternativeCost.codec
      AlternativeCost.MkAlternativeCost
        { AlternativeCost.condition = Nothing,
          AlternativeCost.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []},
          AlternativeCost.payingManaValue = Nothing,
          AlternativeCost.spendOnly = Nothing
        }
      " {\"cost\":{\"mana\":[]}} "
  -- The "as long as" clause (CR 611.3a) on one,
  -- Asmoranomardicadaistinaculdacar's: the condition is the payload a recursive
  -- decoder could lose, so it is round-tripped alongside a mana part that is not
  -- {0}.
  Spec.it s "a conditioned alternative round-trips its condition" $
    CommonSpec.assertCodec
      s
      AlternativeCost.codec
      AlternativeCost.MkAlternativeCost
        { AlternativeCost.condition =
            Just
              ( Condition.Compares
                  ( Compares.MkCompares
                      (Quantity.Tallied (TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally DiscardWay.AnyDiscard (Filter.And []) WhichTurn.ThisTurn)) (PlayerRef.Relative PlayerRelation.You))
                      Comparison.AtLeast
                      (Quantity.Literal 1)
                  )
              ),
          AlternativeCost.cost =
            Cost.MkCost
              { Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.Black) (ManaType.Colored Color.Red))]),
                Cost.components = []
              },
          AlternativeCost.payingManaValue = Nothing,
          AlternativeCost.spendOnly = Nothing
        }
      " {\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"CardsDiscarded\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"cost\":{\"mana\":[{\"type\":\"Hybrid\",\"value\":{\"left\":{\"type\":\"Colored\",\"value\":\"Black\"},\"right\":{\"type\":\"Colored\",\"value\":\"Red\"}}}]}} "
  -- Security Rhox's "Spend only mana produced by Treasures to cast it this way".
  Spec.it s "a spend rule round-trips" $
    CommonSpec.assertCodec
      s
      AlternativeCost.codec
      AlternativeCost.MkAlternativeCost
        { AlternativeCost.condition = Nothing,
          AlternativeCost.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []},
          AlternativeCost.payingManaValue = Nothing,
          AlternativeCost.spendOnly = Just (ManaSpecification.ProducedBy (Set.singleton (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Treasure))))
        }
      " {\"cost\":{\"mana\":[]},\"spendOnly\":{\"type\":\"ProducedBy\",\"value\":[{\"Subtype\":\"Treasure\"}]}} "
  -- Sarkhan, Wanderer to Shiv's "You may pay {X} rather than pay this spell's
  -- mana cost, where X is its mana value."
  Spec.it s "a mana value paid as mana round-trips" $
    CommonSpec.assertCodec
      s
      AlternativeCost.codec
      AlternativeCost.MkAlternativeCost
        { AlternativeCost.condition = Nothing,
          AlternativeCost.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []},
          AlternativeCost.payingManaValue = Just ManaValuePayment.GenericMana,
          AlternativeCost.spendOnly = Nothing
        }
      " {\"cost\":{\"mana\":[]},\"payingManaValue\":\"GenericMana\"} "
