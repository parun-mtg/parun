{-# LANGUAGE Safe #-}

module Parun.Codec.ControlDurationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlDuration as ControlDuration
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlDuration" $ do
  Spec.it s "UntilTurnEnds" $
    CommonSpec.assertCodec
      s
      ControlDuration.codec
      ControlDuration.UntilTurnEnds
      " {\"type\":\"UntilTurnEnds\"} "
  Spec.it s "UntilCombatEnds" $
    CommonSpec.assertCodec
      s
      ControlDuration.codec
      ControlDuration.UntilCombatEnds
      " {\"type\":\"UntilCombatEnds\"} "
  Spec.it s "UntilResolutionEnds" $
    CommonSpec.assertCodec
      s
      ControlDuration.codec
      ControlDuration.UntilResolutionEnds
      " {\"type\":\"UntilResolutionEnds\"} "
  Spec.it s "WhileResolving" $
    CommonSpec.assertCodec
      s
      ControlDuration.codec
      (ControlDuration.WhileResolving (ObjectId.MkObjectId 7))
      " {\"type\":\"WhileResolving\",\"value\":7} "
  Spec.it s "WhileSearching" $
    CommonSpec.assertCodec
      s
      ControlDuration.codec
      ControlDuration.WhileSearching
      " {\"type\":\"WhileSearching\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlDuration.codec
