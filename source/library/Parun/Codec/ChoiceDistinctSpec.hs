{-# LANGUAGE Safe #-}

module Parun.Codec.ChoiceDistinctSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoiceDistinct as ChoiceDistinct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoiceDistinct" $ do
  Spec.it s "MayRepeat" $
    CommonSpec.assertCodec
      s
      ChoiceDistinct.codec
      ChoiceDistinct.MayRepeat
      " \"MayRepeat\" "
  Spec.it s "Distinct" $
    CommonSpec.assertCodec
      s
      ChoiceDistinct.codec
      ChoiceDistinct.Distinct
      " \"Distinct\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ChoiceDistinct.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ChoiceDistinct.codec
