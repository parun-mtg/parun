{-# LANGUAGE Safe #-}

module Parun.Codec.CounterabilitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Counterability as Counterability
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Counterability as Counterability

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Counterability" $ do
  Spec.it s "Counterable" $
    CommonSpec.assertCodec
      s
      Counterability.codec
      Counterability.Counterable
      " {\"type\":\"Counterable\"} "
  Spec.it s "CantBeCountered" $
    CommonSpec.assertCodec
      s
      Counterability.codec
      (Counterability.CantBeCountered Nothing)
      " {\"type\":\"CantBeCountered\"} "
  Spec.it s "CantBeCountered, conditionally" $
    CommonSpec.assertCodec
      s
      Counterability.codec
      (Counterability.CantBeCountered (Just (Condition.Any [])))
      " {\"type\":\"CantBeCountered\",\"value\":{\"type\":\"Any\",\"value\":[]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Counterability.codec
