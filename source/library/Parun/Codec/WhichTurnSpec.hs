{-# LANGUAGE Safe #-}

module Parun.Codec.WhichTurnSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.WhichTurn as WhichTurn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.WhichTurn as WhichTurn

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.WhichTurn" $ do
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      WhichTurn.codec
      WhichTurn.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "LastTurn" $
    CommonSpec.assertCodec
      s
      WhichTurn.codec
      WhichTurn.LastTurn
      " \"LastTurn\" "
  Spec.it s "SinceOwnLastTurn" $
    CommonSpec.assertCodec
      s
      WhichTurn.codec
      WhichTurn.SinceOwnLastTurn
      " \"SinceOwnLastTurn\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s WhichTurn.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s WhichTurn.codec
