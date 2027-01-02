{-# LANGUAGE Safe #-}

module Parun.Codec.InstructionRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InstructionR as InstructionR
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InstructionR" $ do
  -- CR 705.1: Krark's Thumb.
  Spec.it s "MkInstructionR" $
    CommonSpec.assertCodec
      s
      InstructionR.codec
      (InstructionR.MkInstructionR PlayerInstruction.FlipCoin (ControllerRelation.Related PlayerRelation.You) Nothing (InstructionRewrite.Scaled (Scaling.Multiply 2)))
      " {\"instruction\":\"FlipCoin\",\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}}} "
  -- CR 609.1: Ral's Vanguard's "if an instant or sorcery spell you cast would
  -- cause you to".
  Spec.it s "MkInstructionR with a spell filter" $
    CommonSpec.assertCodec
      s
      InstructionR.codec
      (InstructionR.MkInstructionR PlayerInstruction.DrawCards (ControllerRelation.Related PlayerRelation.You) (Just (Filter.WasCastFrom Nothing)) (InstructionRewrite.Scaled (Scaling.AddMore (Quantity.Literal 1))))
      " {\"instruction\":\"DrawCards\",\"whose\":{\"type\":\"You\"},\"spellFilter\":{\"type\":\"WasCastFrom\"},\"rewrite\":{\"type\":\"Scaled\",\"value\":{\"type\":\"AddMore\",\"value\":{\"type\":\"Literal\",\"value\":1}}}} "
