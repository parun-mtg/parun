{-# LANGUAGE Safe #-}

module Parun.Codec.EarlierChoicesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EarlierChoices as EarlierChoices
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EarlierChoices as EarlierChoices

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EarlierChoices" $ do
  Spec.it s "Forgotten" $
    CommonSpec.assertCodec
      s
      EarlierChoices.codec
      EarlierChoices.Forgotten
      " \"Forgotten\" "
  Spec.it s "Kept" $
    CommonSpec.assertCodec
      s
      EarlierChoices.codec
      EarlierChoices.Kept
      " \"Kept\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s EarlierChoices.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EarlierChoices.codec
