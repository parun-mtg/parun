{-# LANGUAGE Safe #-}

module Parun.Codec.SpellExileSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SpellExile as SpellExile
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SpellExile as SpellExile

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpellExile" $ do
  Spec.it s "Rebound" $
    CommonSpec.assertCodec
      s
      SpellExile.codec
      SpellExile.Rebound
      " \"Rebound\" "
  Spec.it s "Adventure" $
    CommonSpec.assertCodec
      s
      SpellExile.codec
      SpellExile.Adventure
      " \"Adventure\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s SpellExile.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s SpellExile.codec
