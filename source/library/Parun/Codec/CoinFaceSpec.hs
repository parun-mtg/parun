{-# LANGUAGE Safe #-}

module Parun.Codec.CoinFaceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CoinFace as CoinFace
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinFace as CoinFace

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CoinFace" $ do
  Spec.it s "Heads" $
    CommonSpec.assertCodec
      s
      CoinFace.codec
      CoinFace.Heads
      " \"Heads\" "
  Spec.it s "Tails" $
    CommonSpec.assertCodec
      s
      CoinFace.codec
      CoinFace.Tails
      " \"Tails\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CoinFace.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CoinFace.codec
