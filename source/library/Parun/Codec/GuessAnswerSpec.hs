{-# LANGUAGE Safe #-}

module Parun.Codec.GuessAnswerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GuessAnswer as GuessAnswer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GuessAnswer as GuessAnswer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GuessAnswer" $ do
  Spec.it s "Holds" $
    CommonSpec.assertCodec
      s
      GuessAnswer.codec
      GuessAnswer.Holds
      " \"Holds\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s GuessAnswer.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s GuessAnswer.codec
