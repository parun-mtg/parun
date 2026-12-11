{-# LANGUAGE Safe #-}

module Parun.Codec.CrownSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Crown as Crown
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Crown as Crown.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Crown" $ do
  Spec.it s "Monarch" $ Common.assertCodec s Crown.codec Crown.Type.Monarch " \"Monarch\" "
  Spec.it s "HeadChef" $ Common.assertCodec s Crown.codec Crown.Type.HeadChef " \"HeadChef\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s Crown.codec
