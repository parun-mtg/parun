{-# LANGUAGE Safe #-}

module Parun.Codec.ChangeCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChangeCount as ChangeCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChangeCount as ChangeCount

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChangeCount" $ do
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      ChangeCount.codec
      ChangeCount.Every
      " \"Every\" "
  Spec.it s "EveryAlike" $
    CommonSpec.assertCodec
      s
      ChangeCount.codec
      ChangeCount.EveryAlike
      " \"EveryAlike\" "
  Spec.it s "One" $
    CommonSpec.assertCodec
      s
      ChangeCount.codec
      ChangeCount.One
      " \"One\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ChangeCount.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ChangeCount.codec
