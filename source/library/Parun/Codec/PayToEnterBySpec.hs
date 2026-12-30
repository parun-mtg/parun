{-# LANGUAGE Safe #-}

module Parun.Codec.PayToEnterBySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayToEnterBy as PayToEnterBy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PayToEnterBy as PayToEnterBy

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayToEnterBy" $ do
  Spec.it s "MayDiscarding" $
    CommonSpec.assertCodec
      s
      PayToEnterBy.codec
      PayToEnterBy.MayDiscarding
      " \"MayDiscarding\" "
