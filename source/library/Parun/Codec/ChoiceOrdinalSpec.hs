{-# LANGUAGE Safe #-}

module Parun.Codec.ChoiceOrdinalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoiceOrdinal" $ do
  Spec.it s "First" $
    CommonSpec.assertCodec
      s
      ChoiceOrdinal.codec
      ChoiceOrdinal.First
      " \"First\" "
  Spec.it s "Second" $
    CommonSpec.assertCodec
      s
      ChoiceOrdinal.codec
      ChoiceOrdinal.Second
      " \"Second\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ChoiceOrdinal.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ChoiceOrdinal.codec
