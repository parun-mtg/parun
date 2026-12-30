{-# LANGUAGE Safe #-}

module Parun.Codec.DamageDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamageDirection as DamageDirection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamageDirection as DamageDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamageDirection" $ do
  Spec.it s "DealtTo" $
    CommonSpec.assertCodec
      s
      DamageDirection.codec
      DamageDirection.DealtTo
      " \"DealtTo\" "
  Spec.it s "DealtBy" $
    CommonSpec.assertCodec
      s
      DamageDirection.codec
      DamageDirection.DealtBy
      " \"DealtBy\" "
