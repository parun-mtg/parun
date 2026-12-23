{-# LANGUAGE Safe #-}

module Parun.Codec.CopyRecipientSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyRecipient as CopyRecipient
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CopyRecipient as CopyRecipient

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyRecipient" $ do
  Spec.it s "ItsHost" $
    CommonSpec.assertCodec s CopyRecipient.codec CopyRecipient.ItsHost " \"ItsHost\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CopyRecipient.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CopyRecipient.codec
