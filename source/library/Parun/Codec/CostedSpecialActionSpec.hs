{-# LANGUAGE Safe #-}

module Parun.Codec.CostedSpecialActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostedSpecialAction as CostedSpecialAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction.Type
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostedSpecialAction" $ do
  Spec.it s "Unlock" $
    CommonSpec.assertCodec
      s
      CostedSpecialAction.codec
      CostedSpecialAction.Type.Unlock
      " {\"type\":\"Unlock\"} "
  Spec.it s "Plot" $
    CommonSpec.assertCodec
      s
      CostedSpecialAction.codec
      CostedSpecialAction.Type.Plot
      " {\"type\":\"Plot\"} "
  Spec.it s "Foretell" $
    CommonSpec.assertCodec
      s
      CostedSpecialAction.codec
      CostedSpecialAction.Type.Foretell
      " {\"type\":\"Foretell\"} "
  Spec.it s "TurnFaceUp" $
    CommonSpec.assertCodec
      s
      CostedSpecialAction.codec
      (CostedSpecialAction.Type.TurnFaceUp (Just TurnUpProcedure.Disguise))
      " {\"type\":\"TurnFaceUp\",\"value\":\"Disguise\"} "
  Spec.it s "TurnFaceUp by any procedure" $
    CommonSpec.assertCodec
      s
      CostedSpecialAction.codec
      (CostedSpecialAction.Type.TurnFaceUp Nothing)
      " {\"type\":\"TurnFaceUp\"} "
