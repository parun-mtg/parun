{-# LANGUAGE Safe #-}

module Parun.Codec.AlternativeKeywordCostSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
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
spec s = Spec.describe s "Parun.Codec.AlternativeKeywordCost" $ do
  -- Kíli the Resourceful's shape: the first equip ability each turn, for {0}.
  Spec.it s "the first equip ability each turn" $
    CommonSpec.assertCodec
      s
      AlternativeKeywordCost.codec
      AlternativeKeywordCost.MkAlternativeKeywordCost
        { AlternativeKeywordCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Equip,
          AlternativeKeywordCost.criterion = Filter.And [],
          AlternativeKeywordCost.onlyFirst = Just (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)),
          AlternativeKeywordCost.cost = Cost.MkCost (Just (ManaCost.MkManaCost [])) []
        }
      " {\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},\"onlyFirst\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"cost\":{\"mana\":[]}} "
  -- onlyFirst and criterion are DEFAULTED, so their absence is its own case.
  Spec.it s "every matching ability" $
    CommonSpec.assertCodec
      s
      AlternativeKeywordCost.codec
      AlternativeKeywordCost.MkAlternativeKeywordCost
        { AlternativeKeywordCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Equip,
          AlternativeKeywordCost.criterion = Filter.And [],
          AlternativeKeywordCost.onlyFirst = Nothing,
          AlternativeKeywordCost.cost = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []
        }
      " {\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}} "
  -- Heart of Kiran's shape: its own crew ability, for a cost with no mana.
  Spec.it s "this permanent's crew ability" $
    CommonSpec.assertCodec
      s
      AlternativeKeywordCost.codec
      AlternativeKeywordCost.MkAlternativeKeywordCost
        { AlternativeKeywordCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Crew,
          AlternativeKeywordCost.criterion = Filter.IsSource,
          AlternativeKeywordCost.onlyFirst = Nothing,
          AlternativeKeywordCost.cost = Cost.MkCost (Just (ManaCost.MkManaCost [])) []
        }
      " {\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Crew\"},\"criterion\":{\"type\":\"IsSource\"},\"cost\":{\"mana\":[]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s AlternativeKeywordCost.codec
