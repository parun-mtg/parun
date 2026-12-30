{-# LANGUAGE Safe #-}

module Parun.Codec.PayObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayObligation as PayObligation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PayObligation as PayObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayObligation" $ do
  -- CR 118.12a's limb, which is every card in the pool but Standstill.
  Spec.it s "Optional" $
    CommonSpec.assertCodec
      s
      PayObligation.codec
      PayObligation.Optional
      " \"Optional\" "
  -- CR 118.12's other limb, Standstill's.
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec
      s
      PayObligation.codec
      PayObligation.Mandatory
      " \"Mandatory\" "
