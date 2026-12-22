{-# LANGUAGE Safe #-}

module Parun.Codec.EntryBearerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryBearer as EntryBearer
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryBearer as EntryBearer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryBearer" $ do
  Spec.it s "AnyObject" $
    Common.assertCodec
      s
      EntryBearer.codec
      EntryBearer.AnyObject
      " \"AnyObject\" "
  Spec.it s "TheEntrant" $
    Common.assertCodec
      s
      EntryBearer.codec
      EntryBearer.TheEntrant
      " \"TheEntrant\" "
  Spec.it s "has a schema" $ Common.assertHasSchema s EntryBearer.codec
