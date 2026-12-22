{-# LANGUAGE Safe #-}

module Parun.Codec.EntryExtentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryExtent as EntryExtent
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryExtent as EntryExtent

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryExtent" $ do
  Spec.it s "EveryMatching" $
    Common.assertCodec
      s
      EntryExtent.codec
      EntryExtent.EveryMatching
      " \"EveryMatching\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s EntryExtent.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s EntryExtent.codec
