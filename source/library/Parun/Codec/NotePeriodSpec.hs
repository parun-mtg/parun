{-# LANGUAGE Safe #-}

module Parun.Codec.NotePeriodSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NotePeriod as NotePeriod
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NotePeriod as NotePeriod

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NotePeriod" $ do
  Spec.it s "Draft" $
    CommonSpec.assertCodec
      s
      NotePeriod.codec
      NotePeriod.Draft
      " \"Draft\" "
  Spec.it s "Game" $
    CommonSpec.assertCodec
      s
      NotePeriod.codec
      NotePeriod.Game
      " \"Game\" "
