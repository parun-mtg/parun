{-# LANGUAGE Safe #-}

module Parun.Codec.ColorlessOptionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ColorlessOption as ColorlessOption
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ColorlessOption as ColorlessOption

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ColorlessOption" $ do
  Spec.it s "ColorsOnly" $
    CommonSpec.assertCodec
      s
      ColorlessOption.codec
      ColorlessOption.ColorsOnly
      " \"ColorsOnly\" "
  Spec.it s "OrColorless" $
    CommonSpec.assertCodec
      s
      ColorlessOption.codec
      ColorlessOption.OrColorless
      " \"OrColorless\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ColorlessOption.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ColorlessOption.codec
