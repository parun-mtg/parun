{-# LANGUAGE Safe #-}

module Parun.Codec.CompanionConditionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CompanionCondition as CompanionCondition
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CompanionCondition as CompanionCondition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ProhibitedCost as ProhibitedCost

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (CompanionCondition.CompanionCondition Keyword.Keyword)
codec = CompanionCondition.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CompanionCondition" $ do
  Spec.it s "EachCard" $
    CommonSpec.assertCodec
      s
      codec
      (CompanionCondition.EachCard (Filter.HasActivatedAbility Nothing ProhibitedCost.EveryCost))
      " {\"type\":\"EachCard\",\"value\":{\"type\":\"HasActivatedAbility\"}} "
  Spec.it s "CardsOverMinimum" $
    CommonSpec.assertCodec
      s
      codec
      (CompanionCondition.CardsOverMinimum 20)
      " {\"type\":\"CardsOverMinimum\",\"value\":20} "
  Spec.it s "DifferentNames" $
    CommonSpec.assertCodec
      s
      codec
      (CompanionCondition.DifferentNames (Filter.Not (Filter.HasCardType CardType.Land)))
      " {\"type\":\"DifferentNames\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  Spec.it s "SharedCardType" $
    CommonSpec.assertCodec
      s
      codec
      (CompanionCondition.SharedCardType (Filter.Not (Filter.HasCardType CardType.Land)))
      " {\"type\":\"SharedCardType\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
