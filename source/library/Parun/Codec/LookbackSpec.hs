{-# LANGUAGE Safe #-}

module Parun.Codec.LookbackSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Lookback as Lookback
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Lookback as Lookback

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Lookback" $ do
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      Lookback.codec
      Lookback.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "ThisCombat" $
    CommonSpec.assertCodec
      s
      Lookback.codec
      Lookback.ThisCombat
      " \"ThisCombat\" "
  Spec.it s "AsThisObject" $
    CommonSpec.assertCodec
      s
      Lookback.codec
      Lookback.AsThisObject
      " \"AsThisObject\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Lookback.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Lookback.codec
