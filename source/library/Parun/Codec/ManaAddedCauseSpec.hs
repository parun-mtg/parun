{-# LANGUAGE Safe #-}

module Parun.Codec.ManaAddedCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaAddedCause as ManaAddedCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaAddedCause as ManaAddedCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaAddedCause" $ do
  Spec.it s "ManaAbility" $
    CommonSpec.assertCodec
      s
      ManaAddedCause.codec
      ManaAddedCause.ManaAbility
      " \"ManaAbility\" "
  Spec.it s "Resolution" $
    CommonSpec.assertCodec
      s
      ManaAddedCause.codec
      ManaAddedCause.Resolution
      " \"Resolution\" "
