{-# LANGUAGE Safe #-}

module Parun.Codec.ChapterMomentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChapterMoment as ChapterMoment
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChapterMoment as ChapterMoment

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChapterMoment" $ do
  Spec.it s "Resolves" $
    CommonSpec.assertCodec
      s
      ChapterMoment.codec
      ChapterMoment.Resolves
      " \"Resolves\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ChapterMoment.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChapterMoment.codec
