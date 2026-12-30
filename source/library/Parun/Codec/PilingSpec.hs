{-# LANGUAGE Safe #-}

module Parun.Codec.PilingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Piling as Piling
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Piling as Piling

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Piling" $ do
  Spec.it s "Shuffled" $
    CommonSpec.assertCodec
      s
      Piling.codec
      Piling.Shuffled
      " \"Shuffled\" "
