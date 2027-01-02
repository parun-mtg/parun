{-# LANGUAGE Safe #-}

module Parun.Codec.CostAnsweredSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostAnswered as CostAnswered
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostAnswered" $ do
  Spec.it s "MkCostAnswered" $
    CommonSpec.assertCodec
      s
      CostAnswered.codec
      (CostAnswered.MkCostAnswered (PlayerId.MkPlayerId 1) (PlayerId.MkPlayerId 0) (CostAnswer.Paid 2))
      " {\"payer\":1,\"controller\":0,\"answer\":{\"type\":\"Paid\",\"value\":2}} "
