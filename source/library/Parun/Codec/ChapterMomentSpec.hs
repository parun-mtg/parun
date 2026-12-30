{-# LANGUAGE Safe #-}

module Parun.Codec.ChapterMomentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChapterMoment as ChapterMoment
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChapterMoment as ChapterMoment

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChapterMoment" $ do
  Spec.it s "Resolves" $
    CommonSpec.assertCodec
      s
      ChapterMoment.codec
      ChapterMoment.Resolves
      " \"Resolves\" "
