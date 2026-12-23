{-# LANGUAGE Safe #-}

module Parun.Codec.RevealWindowSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealWindow as RevealWindow
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RevealWindow as RevealWindow

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealWindow" $ do
  Spec.it s "WhileOnStack" $
    CommonSpec.assertCodec
      s
      RevealWindow.codec
      (RevealWindow.WhileOnStack (ObjectId.MkObjectId 3))
      " {\"type\":\"WhileOnStack\",\"value\":3} "
  Spec.it s "UntilPriority" $
    CommonSpec.assertCodec
      s
      RevealWindow.codec
      RevealWindow.UntilPriority
      " {\"type\":\"UntilPriority\"} "
  Spec.it s "UntilFirstTurn" $
    CommonSpec.assertCodec
      s
      RevealWindow.codec
      RevealWindow.UntilFirstTurn
      " {\"type\":\"UntilFirstTurn\"} "
  Spec.it s "DuringUpkeep" $
    CommonSpec.assertCodec
      s
      RevealWindow.codec
      (RevealWindow.DuringUpkeep 2)
      " {\"type\":\"DuringUpkeep\",\"value\":2} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RevealWindow.codec
