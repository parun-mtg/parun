{-# LANGUAGE Safe #-}

module Parun.Codec.RollEndSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollEnd as RollEnd
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RollEnd as RollEnd

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollEnd" $ do
  Spec.it s "Highest" $
    CommonSpec.assertCodec
      s
      RollEnd.codec
      RollEnd.Highest
      " \"Highest\" "
  Spec.it s "LowestBreakingTies" $
    CommonSpec.assertCodec
      s
      RollEnd.codec
      RollEnd.LowestBreakingTies
      " \"LowestBreakingTies\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RollEnd.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RollEnd.codec
