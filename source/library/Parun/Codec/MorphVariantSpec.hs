{-# LANGUAGE Safe #-}

module Parun.Codec.MorphVariantSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MorphVariant as MorphVariant
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.MorphVariant as MorphVariant

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MorphVariant" $ do
  Spec.it s "Plain (CR 702.37a)" $
    CommonSpec.assertCodec
      s
      MorphVariant.codec
      MorphVariant.Plain
      " \"Plain\" "
  Spec.it s "Mega (CR 702.37b)" $
    CommonSpec.assertCodec
      s
      MorphVariant.codec
      MorphVariant.Mega
      " \"Mega\" "
  Spec.it s "Spell (Spellmorph Raise Dead)" $
    CommonSpec.assertCodec
      s
      MorphVariant.codec
      MorphVariant.Spell
      " \"Spell\" "
