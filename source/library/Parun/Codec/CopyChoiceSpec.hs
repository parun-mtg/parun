{-# LANGUAGE Safe #-}

module Parun.Codec.CopyChoiceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyChoice as CopyChoice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CopyChoice as CopyChoice

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyChoice" $ do
  Spec.it s "ChooseThenTokenOrCast" $
    CommonSpec.assertCodec
      s
      CopyChoice.codec
      CopyChoice.ChooseThenTokenOrCast
      " \"ChooseThenTokenOrCast\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CopyChoice.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CopyChoice.codec
