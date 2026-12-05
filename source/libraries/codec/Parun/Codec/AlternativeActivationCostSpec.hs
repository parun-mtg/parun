{-# LANGUAGE Safe #-}

module Parun.Codec.AlternativeActivationCostSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AlternativeActivationCost as AlternativeActivationCost
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.AlternativeActivationCost as AlternativeActivationCost
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AlternativeActivationCost" $ do
  -- Kíli the Resourceful's shape: the first equip ability each turn, for {0}.
  Spec.it s "the first equip ability each turn" $
    Common.assertCodec
      s
      AlternativeActivationCost.codec
      AlternativeActivationCost.MkAlternativeActivationCost
        { AlternativeActivationCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Equip,
          AlternativeActivationCost.criterion = Filter.And [],
          AlternativeActivationCost.onlyFirst = Just (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)),
          AlternativeActivationCost.cost = Cost.MkCost (Just (ManaCost.MkManaCost [])) []
        }
      " {\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},\"onlyFirst\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"cost\":{\"mana\":[]}} "
  -- onlyFirst and criterion are DEFAULTED, so their absence is its own case.
  Spec.it s "every matching ability" $
    Common.assertCodec
      s
      AlternativeActivationCost.codec
      AlternativeActivationCost.MkAlternativeActivationCost
        { AlternativeActivationCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Equip,
          AlternativeActivationCost.criterion = Filter.And [],
          AlternativeActivationCost.onlyFirst = Nothing,
          AlternativeActivationCost.cost = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []
        }
      " {\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}} "
  -- Heart of Kiran's shape: its own crew ability, for a cost with no mana.
  Spec.it s "this permanent's crew ability" $
    Common.assertCodec
      s
      AlternativeActivationCost.codec
      AlternativeActivationCost.MkAlternativeActivationCost
        { AlternativeActivationCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Crew,
          AlternativeActivationCost.criterion = Filter.IsSource,
          AlternativeActivationCost.onlyFirst = Nothing,
          AlternativeActivationCost.cost = Cost.MkCost (Just (ManaCost.MkManaCost [])) []
        }
      " {\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Crew\"},\"criterion\":{\"type\":\"IsSource\"},\"cost\":{\"mana\":[]}} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s AlternativeActivationCost.codec
