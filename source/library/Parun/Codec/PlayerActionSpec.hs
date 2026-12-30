{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerAction as PlayerAction

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerAction" $ do
  Spec.it s "Scry" $
    CommonSpec.assertCodec
      s
      PlayerAction.codec
      PlayerAction.Scry
      " \"Scry\" "
