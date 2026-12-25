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
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DamageExtent.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s DamageExtent.codec
