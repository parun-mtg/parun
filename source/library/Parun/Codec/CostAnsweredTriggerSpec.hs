{-# LANGUAGE Safe #-}

module Parun.Codec.CostAnsweredTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostAnsweredTrigger" $ do
  Spec.it s "MkCostAnsweredTrigger, a cost paid" $
    CommonSpec.assertCodec
      s
      CostAnsweredTrigger.codec
      (CostAnsweredTrigger.MkCostAnsweredTrigger PlayerRelation.Opponent PlayerRelation.You Nothing)
      " {\"payer\":\"Opponent\",\"controller\":\"You\"} "
  Spec.it s "MkCostAnsweredTrigger, a cost declined" $
    CommonSpec.assertCodec
      s
      CostAnsweredTrigger.codec
      (CostAnsweredTrigger.MkCostAnsweredTrigger PlayerRelation.AnyPlayer PlayerRelation.You (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])))
      " {\"payer\":\"AnyPlayer\",\"controller\":\"You\",\"declined\":[{\"type\":\"Generic\",\"value\":1}]} "
