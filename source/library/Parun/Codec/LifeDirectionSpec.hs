{-# LANGUAGE Safe #-}

module Parun.Codec.LifeDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeDirection as LifeDirection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LifeDirection as LifeDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeDirection" $ do
  Spec.it s "Gained" $
    CommonSpec.assertCodec
      s
      LifeDirection.codec
      LifeDirection.Gained
      " \"Gained\" "
  Spec.it s "Lost" $
    CommonSpec.assertCodec
      s
      LifeDirection.codec
      LifeDirection.Lost
      " \"Lost\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s LifeDirection.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeDirection.codec
