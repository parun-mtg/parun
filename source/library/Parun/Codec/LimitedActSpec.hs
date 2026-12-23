{-# LANGUAGE Safe #-}

module Parun.Codec.LimitedActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LimitedAct as LimitedAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LimitedAct as LimitedAct

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LimitedAct" $ do
  Spec.it s "Venture" $
    CommonSpec.assertCodec s LimitedAct.codec LimitedAct.Venture " \"Venture\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s LimitedAct.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LimitedAct.codec
