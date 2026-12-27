{-# LANGUAGE Safe #-}

module Parun.Codec.GoalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Goal as Goal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Goal as Goal.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Goal" $ do
  Spec.it s "a win by a turn" $
    CommonSpec.assertCodec s Goal.codec (Goal.Type.WinBy 1) " {\"WinBy\":1} "
  Spec.it s "a survival to a turn" $
    CommonSpec.assertCodec s Goal.codec (Goal.Type.SurviveTo 3) " {\"SurviveTo\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Goal.codec
