{-# LANGUAGE Safe #-}

module Parun.Codec.StateBasedActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StateBasedAction as StateBasedAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.StateBasedAction as StateBasedAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StateBasedAction" $ do
  Spec.it s "ZeroToughness" $
    CommonSpec.assertCodec
      s
      StateBasedAction.codec
      StateBasedAction.ZeroToughness
      " \"ZeroToughness\" "
  Spec.it s "ZeroLoyalty" $
    CommonSpec.assertCodec
      s
      StateBasedAction.codec
      StateBasedAction.ZeroLoyalty
      " \"ZeroLoyalty\" "
  Spec.it s "LegendRule" $
    CommonSpec.assertCodec
      s
      StateBasedAction.codec
      StateBasedAction.LegendRule
      " \"LegendRule\" "
  -- CR 704 / Rules Lawyer.
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      StateBasedAction.codec
      StateBasedAction.Every
      " \"Every\" "
