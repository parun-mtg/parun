{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardWaySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DiscardWay as DiscardWay
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DiscardWay as DiscardWay

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DiscardWay" $ do
  Spec.it s "Cycled" $
    CommonSpec.assertCodec
      s
      DiscardWay.codec
      DiscardWay.Cycled
      " \"Cycled\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DiscardWay.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DiscardWay.codec
