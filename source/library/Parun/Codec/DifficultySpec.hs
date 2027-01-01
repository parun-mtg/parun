{-# LANGUAGE Safe #-}

module Parun.Codec.DifficultySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Difficulty as Difficulty
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Difficulty as Difficulty.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Difficulty" $ do
  Spec.it s "MkHard" $
    CommonSpec.assertCodec s Difficulty.codec Difficulty.Type.MkHard " \"hard\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Difficulty.codec
