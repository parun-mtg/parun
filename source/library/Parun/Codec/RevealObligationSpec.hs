{-# LANGUAGE Safe #-}

module Parun.Codec.RevealObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealObligation as RevealObligation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RevealObligation as RevealObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealObligation" $ do
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec
      s
      RevealObligation.codec
      RevealObligation.Mandatory
      " \"Mandatory\" "
  Spec.it s "Optional" $
    CommonSpec.assertCodec
      s
      RevealObligation.codec
      RevealObligation.Optional
      " \"Optional\" "
