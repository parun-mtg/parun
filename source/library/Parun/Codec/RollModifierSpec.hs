{-# LANGUAGE Safe #-}

module Parun.Codec.RollModifierSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollModifier as RollModifier
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RerollReach as RerollReach
import qualified Parun.Types.RollModifier as RollModifier
import qualified Parun.Types.RollShift as RollShift
import qualified Parun.Types.SwapSource as SwapSource

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollModifier" $ do
  -- CR 706.2b's first step: Clam-I-Am.
  Spec.it s "Reroll" $
    CommonSpec.assertCodec
      s
      RollModifier.codec
      (RollModifier.Reroll RerollReach.ThatDie)
      " {\"type\":\"Reroll\",\"value\":\"ThatDie\"} "
  -- CR 706.2b's second step: Night Shift of the Living Dead.
  Spec.it s "Shift" $
    CommonSpec.assertCodec
      s
      RollModifier.codec
      (RollModifier.Shift (RollShift.MkRollShift 1 RollShift.eitherWay False))
      " {\"type\":\"Shift\",\"value\":{\"amount\":1}} "
  -- CR 706.8a: Socketed Sprocketer.
  Spec.it s "Swap" $
    CommonSpec.assertCodec
      s
      RollModifier.codec
      (RollModifier.Swap SwapSource.StoredResult)
      " {\"type\":\"Swap\",\"value\":\"StoredResult\"} "
