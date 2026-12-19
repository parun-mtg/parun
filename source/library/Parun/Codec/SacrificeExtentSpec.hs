{-# LANGUAGE Safe #-}

module Parun.Codec.SacrificeExtentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SacrificeExtent as SacrificeExtent
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.SacrificeExtent as SacrificeExtent

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SacrificeExtent" $ do
  Spec.it s "EveryMatching" $
    Common.assertCodec
      s
      SacrificeExtent.codec
      SacrificeExtent.EveryMatching
      " \"EveryMatching\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s SacrificeExtent.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s SacrificeExtent.codec
