{-# LANGUAGE Safe #-}

module Parun.Codec.RemovalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Removal as Removal
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Removal as Removal

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Removal" $ do
  Spec.it s "Sacrifice" $
    Common.assertCodec s Removal.codec Removal.Sacrifice " \"Sacrifice\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s Removal.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s Removal.codec
