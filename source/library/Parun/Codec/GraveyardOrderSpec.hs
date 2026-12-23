{-# LANGUAGE Safe #-}

module Parun.Codec.GraveyardOrderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GraveyardOrder as GraveyardOrder
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GraveyardOrder as GraveyardOrder.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GraveyardOrder" $ do
  Spec.it s "Matters" $
    CommonSpec.assertCodec s GraveyardOrder.codec GraveyardOrder.Type.Matters " \"Matters\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s GraveyardOrder.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s GraveyardOrder.codec
