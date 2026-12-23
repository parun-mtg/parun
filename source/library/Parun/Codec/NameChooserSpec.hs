{-# LANGUAGE Safe #-}

module Parun.Codec.NameChooserSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NameChooser as NameChooser
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NameChooser as NameChooser

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NameChooser" $ do
  Spec.it s "AnyChooser" $
    CommonSpec.assertCodec
      s
      NameChooser.codec
      NameChooser.AnyChooser
      " \"AnyChooser\" "
  Spec.it s "CandidateOwner" $
    CommonSpec.assertCodec
      s
      NameChooser.codec
      NameChooser.CandidateOwner
      " \"CandidateOwner\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s NameChooser.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s NameChooser.codec
