{-# LANGUAGE Safe #-}

module Parun.Codec.DaytimeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Daytime as Daytime

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Daytime" $ do
  Spec.it s "Day" $
    CommonSpec.assertCodec
      s
      Daytime.codec
      Daytime.Day
      " \"Day\" "
  Spec.it s "Night" $
    CommonSpec.assertCodec
      s
      Daytime.codec
      Daytime.Night
      " \"Night\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Daytime.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Daytime.codec
