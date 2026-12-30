{-# LANGUAGE Safe #-}

module Parun.Codec.ReplacementProvenanceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReplacementProvenance as ReplacementProvenance
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ReplacementProvenance as ReplacementProvenance

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReplacementProvenance" $ do
  Spec.it s "Printed" $
    CommonSpec.assertCodec
      s
      ReplacementProvenance.codec
      ReplacementProvenance.Printed
      " \"Printed\" "
  Spec.it s "Minted" $
    CommonSpec.assertCodec
      s
      ReplacementProvenance.codec
      ReplacementProvenance.Minted
      " \"Minted\" "
