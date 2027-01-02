{-# LANGUAGE Safe #-}

module Parun.Codec.TextBoxMoveSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TextBoxMove as TextBoxMove
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TextBoxMove as TextBoxMove

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TextBoxMove" $ do
  Spec.it s "Exchange" $
    CommonSpec.assertCodec
      s
      TextBoxMove.codec
      TextBoxMove.Exchange
      " \"Exchange\" "

  Spec.it s "Steal" $
    CommonSpec.assertCodec
      s
      TextBoxMove.codec
      TextBoxMove.Steal
      " \"Steal\" "

  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TextBoxMove.codec
