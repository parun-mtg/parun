{-# LANGUAGE Safe #-}

module Parun.Codec.RemovalIsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RemovalIs as RemovalIs
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RemovalIs as RemovalIs

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RemovalIs" $ do
  Spec.it s "NotSacrificed" $
    CommonSpec.assertCodec s RemovalIs.codec RemovalIs.NotSacrificed " \"NotSacrificed\" "
