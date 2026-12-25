{-# LANGUAGE Safe #-}

module Parun.Codec.PilingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Piling as Piling
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Piling as Piling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Piling" $ do
  Spec.it s "Shuffled" $
    CommonSpec.assertCodec
      s
      Piling.codec
      Piling.Shuffled
      " \"Shuffled\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Piling.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Piling.codec
