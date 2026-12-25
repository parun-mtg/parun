{-# LANGUAGE Safe #-}

module Parun.Codec.ControlPlayerNextSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlPlayerNext as ControlPlayerNext
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSpan as ControlSpan
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlPlayerNext" $ do
  Spec.it s "MkControlPlayerNext" $
    CommonSpec.assertCodec
      s
      ControlPlayerNext.codec
      ( ControlPlayerNext.MkControlPlayerNext
          { ControlPlayerNext.slot = SlotName.MkSlotName (Text.pack "target"),
            ControlPlayerNext.during = ControlSpan.NextCombatPhase,
            ControlPlayerNext.decider = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"slot\":\"target\",\"during\":\"NextCombatPhase\"} "
  Spec.it s "with a decider" $
    CommonSpec.assertCodec
      s
      ControlPlayerNext.codec
      ( ControlPlayerNext.MkControlPlayerNext
          { ControlPlayerNext.slot = SlotName.MkSlotName (Text.pack "second"),
            ControlPlayerNext.during = ControlSpan.NextTurn,
            ControlPlayerNext.decider = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "first"))
          }
      )
      " {\"slot\":\"second\",\"during\":\"NextTurn\",\"decider\":{\"type\":\"InSlot\",\"value\":\"first\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlPlayerNext.codec
