{-# LANGUAGE Safe #-}

module Parun.Codec.GuessAnswerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GuessAnswer as GuessAnswer
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.GuessAnswer as GuessAnswer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GuessAnswer" $ do
  Spec.it s "Holds" $
    Common.assertCodec
      s
      GuessAnswer.codec
      GuessAnswer.Holds
      " \"Holds\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s GuessAnswer.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s GuessAnswer.codec
