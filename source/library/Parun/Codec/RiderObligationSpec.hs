{-# LANGUAGE Safe #-}

module Parun.Codec.RiderObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RiderObligation as RiderObligation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RiderObligation as RiderObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RiderObligation" $ do
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec
      s
      RiderObligation.codec
      RiderObligation.Mandatory
      " \"Mandatory\" "
  Spec.it s "Optional" $
    CommonSpec.assertCodec
      s
      RiderObligation.codec
      RiderObligation.Optional
      " \"Optional\" "
