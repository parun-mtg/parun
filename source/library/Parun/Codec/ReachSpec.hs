{-# LANGUAGE Safe #-}

module Parun.Codec.ReachSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Reach as Reach
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Reach as Reach

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Reach" $ do
  Spec.it s "PublicZone" $
    CommonSpec.assertCodec
      s
      Reach.codec
      Reach.PublicZone
      " \"PublicZone\" "
  Spec.it s "AnyZone" $
    CommonSpec.assertCodec
      s
      Reach.codec
      Reach.AnyZone
      " \"AnyZone\" "
  Spec.it s "EvenPhasedOut" $
    CommonSpec.assertCodec
      s
      Reach.codec
      Reach.EvenPhasedOut
      " \"EvenPhasedOut\" "
