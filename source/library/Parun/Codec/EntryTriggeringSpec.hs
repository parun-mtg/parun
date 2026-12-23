{-# LANGUAGE Safe #-}

module Parun.Codec.EntryTriggeringSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryTriggering as EntryTriggering
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryTriggering as EntryTriggering

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryTriggering" $ do
  Spec.it s "NoTrigger" $
    CommonSpec.assertCodec
      s
      EntryTriggering.codec
      EntryTriggering.NoTrigger
      " \"NoTrigger\" "
  Spec.it s "AnAdditionalTime" $
    CommonSpec.assertCodec
      s
      EntryTriggering.codec
      EntryTriggering.AnAdditionalTime
      " \"AnAdditionalTime\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s EntryTriggering.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EntryTriggering.codec
