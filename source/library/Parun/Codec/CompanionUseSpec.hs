{-# LANGUAGE Safe #-}

module Parun.Codec.CompanionUseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CompanionUse as CompanionUse
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CompanionUse as CompanionUse

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CompanionUse" $ do
  Spec.it s "PutIntoHand" $
    CommonSpec.assertCodec s CompanionUse.codec CompanionUse.PutIntoHand " \"PutIntoHand\" "
  Spec.it s "Cast" $
    CommonSpec.assertCodec s CompanionUse.codec CompanionUse.Cast " \"Cast\" "
