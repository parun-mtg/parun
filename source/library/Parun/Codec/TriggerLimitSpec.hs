{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerLimitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggerLimit as TriggerLimit
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.TriggerLimit as TriggerLimit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggerLimit" $ do
  Spec.it s "Unlimited" $
    Common.assertCodec
      s
      TriggerLimit.codec
      TriggerLimit.Unlimited
      " {\"type\":\"Unlimited\"} "
  -- "This ability triggers only once each turn": the spender is elided.
  Spec.it s "PerTurn spent on triggering" $
    Common.assertCodec
      s
      TriggerLimit.codec
      (TriggerLimit.PerTurn (SpentOn.Triggering 1))
      " {\"type\":\"PerTurn\"} "
  -- "This ability triggers only twice each turn" (Nadu, Winged Wisdom).
  Spec.it s "PerTurn spent on triggering twice" $
    Common.assertCodec
      s
      TriggerLimit.codec
      (TriggerLimit.PerTurn (SpentOn.Triggering 2))
      " {\"type\":\"PerTurn\",\"value\":{\"type\":\"Triggering\",\"value\":2}} "
  -- CR 603.2h's "Do this only once each turn".
  Spec.it s "PerTurn spent on taking the instruction" $
    Common.assertCodec
      s
      TriggerLimit.codec
      (TriggerLimit.PerTurn (SpentOn.TakingInstruction (ClauseIndex.MkClauseIndex 0)))
      " {\"type\":\"PerTurn\",\"value\":{\"type\":\"TakingInstruction\",\"value\":0}} "
  Spec.it s "OncePerGame" $
    Common.assertCodec
      s
      TriggerLimit.codec
      TriggerLimit.OncePerGame
      " {\"type\":\"OncePerGame\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s TriggerLimit.codec
