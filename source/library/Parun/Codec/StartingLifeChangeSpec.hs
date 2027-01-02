{-# LANGUAGE Safe #-}

module Parun.Codec.StartingLifeChangeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StartingLifeChange as StartingLifeChange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.StartingLifeChange as StartingLifeChange

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StartingLifeChange" $ do
  Spec.it s "IncreasedBy" $
    CommonSpec.assertCodec s StartingLifeChange.codec (StartingLifeChange.IncreasedBy 10) " {\"type\":\"IncreasedBy\",\"value\":10} "

  Spec.it s "SetTo" $
    CommonSpec.assertCodec s StartingLifeChange.codec (StartingLifeChange.SetTo 30) " {\"type\":\"SetTo\",\"value\":30} "
