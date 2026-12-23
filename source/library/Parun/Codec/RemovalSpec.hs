{-# LANGUAGE Safe #-}

module Parun.Codec.RemovalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Removal as Removal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Removal as Removal

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Removal" $ do
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec s Removal.codec Removal.Sacrifice " \"Sacrifice\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Removal.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Removal.codec
