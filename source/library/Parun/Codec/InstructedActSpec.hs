{-# LANGUAGE Safe #-}

module Parun.Codec.InstructedActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InstructedAct as InstructedAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.InstructedAct as InstructedAct

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InstructedAct" $ do
  Spec.it s "GroupIntoPile" $
    CommonSpec.assertCodec
      s
      InstructedAct.codec
      InstructedAct.GroupIntoPile
      " \"GroupIntoPile\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s InstructedAct.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s InstructedAct.codec
