{-# LANGUAGE Safe #-}

module Parun.Codec.RerollReachSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RerollReach as RerollReach
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RerollReach as RerollReach

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RerollReach" $ do
  Spec.it s "ThatDie" $
    CommonSpec.assertCodec
      s
      RerollReach.codec
      RerollReach.ThatDie
      " \"ThatDie\" "
  Spec.it s "AnyOfTheDice" $
    CommonSpec.assertCodec
      s
      RerollReach.codec
      RerollReach.AnyOfTheDice
      " \"AnyOfTheDice\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RerollReach.codec
