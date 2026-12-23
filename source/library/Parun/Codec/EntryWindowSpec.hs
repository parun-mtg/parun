{-# LANGUAGE Safe #-}

module Parun.Codec.EntryWindowSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryWindow as EntryWindow
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryWindow as EntryWindow

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryWindow" $ do
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      EntryWindow.codec
      EntryWindow.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "SinceOwnLastTurn" $
    CommonSpec.assertCodec
      s
      EntryWindow.codec
      EntryWindow.SinceOwnLastTurn
      " \"SinceOwnLastTurn\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s EntryWindow.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntryWindow.codec
