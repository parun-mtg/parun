{-# LANGUAGE Safe #-}

module Parun.Codec.NextDamageOutcomeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NextDamageOutcome as NextDamageOutcome
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.Rounding as Rounding

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NextDamageOutcome" $ do
  Spec.it s "Prevented" $
    CommonSpec.assertCodec
      s
      NextDamageOutcome.codec
      NextDamageOutcome.Prevented
      " {\"type\":\"Prevented\"} "
  Spec.it s "PreventedAllBut" $
    CommonSpec.assertCodec
      s
      NextDamageOutcome.codec
      (NextDamageOutcome.PreventedAllBut 1)
      " {\"type\":\"PreventedAllBut\",\"value\":1} "
  Spec.it s "PreventedHalf" $
    CommonSpec.assertCodec
      s
      NextDamageOutcome.codec
      (NextDamageOutcome.PreventedHalf Rounding.Down)
      " {\"type\":\"PreventedHalf\",\"value\":\"Down\"} "
  Spec.it s "AlsoToSourceController" $
    CommonSpec.assertCodec
      s
      NextDamageOutcome.codec
      NextDamageOutcome.AlsoToSourceController
      " {\"type\":\"AlsoToSourceController\"} "
  Spec.it s "Multiplied" $
    CommonSpec.assertCodec
      s
      NextDamageOutcome.codec
      (NextDamageOutcome.Multiplied 2)
      " {\"type\":\"Multiplied\",\"value\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s NextDamageOutcome.codec
