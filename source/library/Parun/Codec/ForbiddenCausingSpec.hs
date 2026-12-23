{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenCausingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForbiddenCausing as ForbiddenCausing
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.StackObjectKind as StackObjectKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForbiddenCausing" $ do
  Spec.it s "MkForbiddenCausing, any spell or ability and any object" $
    CommonSpec.assertCodec
      s
      ForbiddenCausing.codec
      (ForbiddenCausing.MkForbiddenCausing CausedAct.Discard (PlayerScope.Related PlayerRelation.Opponent) Nothing (Filter.And []))
      " {\"act\":\"Discard\",\"cause\":{\"type\":\"Opponent\"}} "
  Spec.it s "MkForbiddenCausing, triggered abilities and tokens" $
    CommonSpec.assertCodec
      s
      ForbiddenCausing.codec
      (ForbiddenCausing.MkForbiddenCausing CausedAct.Exile (PlayerScope.Related PlayerRelation.You) (Just StackObjectKind.TriggeredAbility) Filter.IsToken)
      " {\"act\":\"Exile\",\"cause\":{\"type\":\"You\"},\"sourceKind\":\"TriggeredAbility\",\"matching\":{\"type\":\"IsToken\"}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ForbiddenCausing.codec
