{-# LANGUAGE Safe #-}

module Parun.Codec.DamageExtentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamageExtent as DamageExtent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamageExtent as DamageExtent

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamageExtent" $ do
  Spec.it s "Overall" $
    CommonSpec.assertCodec
      s
      DamageExtent.codec
      DamageExtent.Overall
      " \"Overall\" "
  Spec.it s "GreatestPair" $
    CommonSpec.assertCodec
      s
      DamageExtent.codec
      DamageExtent.GreatestPair
      " \"GreatestPair\" "
