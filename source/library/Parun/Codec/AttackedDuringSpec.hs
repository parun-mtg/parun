{-# LANGUAGE Safe #-}

module Parun.Codec.AttackedDuringSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackedDuring as AttackedDuring
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackedDuring as AttackedDuring

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackedDuring" $ do
  Spec.it s "TheirLastTurn" $
    CommonSpec.assertCodec
      s
      AttackedDuring.codec
      AttackedDuring.TheirLastTurn
      " \"TheirLastTurn\" "
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      AttackedDuring.codec
      AttackedDuring.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "TheirLastCombat" $
    CommonSpec.assertCodec
      s
      AttackedDuring.codec
      AttackedDuring.TheirLastCombat
      " \"TheirLastCombat\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AttackedDuring.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackedDuring.codec
