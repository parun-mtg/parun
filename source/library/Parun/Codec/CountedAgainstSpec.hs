{-# LANGUAGE Safe #-}

module Parun.Codec.CountedAgainstSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CountedAgainst as CountedAgainst
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CountedAgainst as CountedAgainst

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CountedAgainst" $ do
  Spec.it s "PaidFor" $
    CommonSpec.assertCodec
      s
      CountedAgainst.codec
      CountedAgainst.PaidFor
      " \"PaidFor\" "
