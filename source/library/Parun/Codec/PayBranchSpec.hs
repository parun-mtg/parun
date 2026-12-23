{-# LANGUAGE Safe #-}

module Parun.Codec.PayBranchSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayBranch as PayBranch
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PayBranch as PayBranch

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayBranch" $ do
  Spec.it s "IfPaid" $
    CommonSpec.assertCodec
      s
      PayBranch.codec
      (PayBranch.IfPaid Nothing)
      " \"IfPaid\" "
  Spec.it s "IfPaid naming an option" $
    CommonSpec.assertCodec
      s
      PayBranch.codec
      (PayBranch.IfPaid (Just 0))
      " { \"IfPaid\": 0 } "
  Spec.it s "IfNotPaid" $
    CommonSpec.assertCodec
      s
      PayBranch.codec
      PayBranch.IfNotPaid
      " \"IfNotPaid\" "
  Spec.it s "IfNonePaid" $
    CommonSpec.assertCodec
      s
      PayBranch.codec
      PayBranch.IfNonePaid
      " \"IfNonePaid\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PayBranch.codec
