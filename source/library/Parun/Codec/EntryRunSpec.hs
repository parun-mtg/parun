{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRunSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryRun as EntryRun
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryRun as EntryRun

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryRun" $ do
  Spec.it s "ThenByPutter" $
    CommonSpec.assertCodec
      s
      EntryRun.codec
      EntryRun.ThenByPutter
      " \"ThenByPutter\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s EntryRun.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntryRun.codec
