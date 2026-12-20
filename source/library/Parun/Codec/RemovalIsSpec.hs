{-# LANGUAGE Safe #-}

module Parun.Codec.RemovalIsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RemovalIs as RemovalIs
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.RemovalIs as RemovalIs

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RemovalIs" $ do
  Spec.it s "NotSacrificed" $
    Common.assertCodec s RemovalIs.codec RemovalIs.NotSacrificed " \"NotSacrificed\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s RemovalIs.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s RemovalIs.codec
