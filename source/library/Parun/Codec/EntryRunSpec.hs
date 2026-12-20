{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRunSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryRun as EntryRun
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryRun as EntryRun

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryRun" $ do
  Spec.it s "ThenByPutter" $
    Common.assertCodec
      s
      EntryRun.codec
      EntryRun.ThenByPutter
      " \"ThenByPutter\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s EntryRun.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s EntryRun.codec
