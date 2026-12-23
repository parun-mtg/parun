{-# LANGUAGE Safe #-}

module Parun.Codec.AloneAmongSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AloneAmong as AloneAmong
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AloneAmong as AloneAmong

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AloneAmong" $ do
  Spec.it s "AttackersOfItsPlayer" $
    CommonSpec.assertCodec
      s
      AloneAmong.codec
      AloneAmong.AttackersOfItsPlayer
      " \"AttackersOfItsPlayer\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AloneAmong.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AloneAmong.codec
