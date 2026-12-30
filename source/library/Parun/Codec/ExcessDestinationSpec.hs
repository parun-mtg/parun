{-# LANGUAGE Safe #-}

module Parun.Codec.ExcessDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExcessDestination as ExcessDestination
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExcessDestination as ExcessDestination

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExcessDestination" $ do
  Spec.it s "ToRecipientController" $
    CommonSpec.assertCodec
      s
      ExcessDestination.codec
      ExcessDestination.ToRecipientController
      " \"ToRecipientController\" "
