{-# LANGUAGE Safe #-}

module Parun.Codec.DieRollRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DieRollR as DieRollR
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.IgnoredRoll as IgnoredRoll
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DieRollR" $ do
  -- CR 706.6: Pixie Guide.
  Spec.it s "MkDieRollR" $
    CommonSpec.assertCodec
      s
      DieRollR.codec
      (DieRollR.MkDieRollR (ControllerRelation.Related PlayerRelation.You) (DieRollRewrite.ExtraIgnoring IgnoredRoll.Lowest))
      " {\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"ExtraIgnoring\",\"value\":\"Lowest\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DieRollR.codec
