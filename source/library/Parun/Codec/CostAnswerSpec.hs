{-# LANGUAGE Safe #-}

module Parun.Codec.CostAnswerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostAnswer as CostAnswer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostAnswer" $ do
  Spec.it s "Paid" $
    CommonSpec.assertCodec
      s
      CostAnswer.codec
      (CostAnswer.Paid 2)
      " {\"type\":\"Paid\",\"value\":2} "
  Spec.it s "Declined" $
    CommonSpec.assertCodec
      s
      CostAnswer.codec
      (CostAnswer.Declined (ManaCost.MkManaCost [ManaSymbol.Generic 1]))
      " {\"type\":\"Declined\",\"value\":[{\"type\":\"Generic\",\"value\":1}]} "
