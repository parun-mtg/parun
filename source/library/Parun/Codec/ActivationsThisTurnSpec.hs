{-# LANGUAGE Safe #-}

module Parun.Codec.ActivationsThisTurnSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProhibitedCost as ProhibitedCost

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActivationsThisTurn" $ do
  Spec.it s "empty criteria encode as an empty object" $
    CommonSpec.assertCodec
      s
      ActivationsThisTurn.codec
      ( ActivationsThisTurn.MkActivationsThisTurn
          { ActivationsThisTurn.activator = PlayerRef.Relative PlayerRelation.You,
            ActivationsThisTurn.source = Filter.And [],
            ActivationsThisTurn.criteria = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
          }
      )
      " {\"activator\":{\"type\":\"Relative\",\"value\":\"You\"},\"source\":{\"type\":\"And\",\"value\":[]},\"criteria\":{}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ActivationsThisTurn.codec
