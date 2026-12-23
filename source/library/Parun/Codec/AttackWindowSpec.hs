{-# LANGUAGE Safe #-}

module Parun.Codec.AttackWindowSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackWindow as AttackWindow
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackWindow as AttackWindow

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackWindow" $ do
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      AttackWindow.codec
      AttackWindow.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "ThisCombat" $
    CommonSpec.assertCodec
      s
      AttackWindow.codec
      AttackWindow.ThisCombat
      " \"ThisCombat\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AttackWindow.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackWindow.codec
