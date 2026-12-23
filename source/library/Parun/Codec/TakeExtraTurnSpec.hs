{-# LANGUAGE Safe #-}

module Parun.Codec.TakeExtraTurnSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TakeExtraTurn as TakeExtraTurn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TakeExtraTurn" $ do
  -- CR 500.7. The skipped phases are a SET, written ascending, and Common.set's
  -- decoder rejects a repeat so the schema's uniqueItems stays honest.
  Spec.it s "MkTakeExtraTurn, no skipped phases" $
    CommonSpec.assertCodec
      s
      TakeExtraTurn.codec
      ( TakeExtraTurn.MkTakeExtraTurn
          { TakeExtraTurn.player = PlayerRef.Relative PlayerRelation.You,
            TakeExtraTurn.skips = Set.empty,
            TakeExtraTurn.count = Quantity.Literal 1,
            TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"skips\":[]} "
  Spec.it s "MkTakeExtraTurn, skipped phases are written in order" $
    CommonSpec.assertCodec
      s
      TakeExtraTurn.codec
      ( TakeExtraTurn.MkTakeExtraTurn
          { TakeExtraTurn.player = PlayerRef.Relative PlayerRelation.You,
            TakeExtraTurn.skips = Set.fromList [PhaseSelector.CombatPhase, PhaseSelector.BeginningPhase],
            TakeExtraTurn.count = Quantity.Literal 1,
            TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"skips\":[{\"type\":\"BeginningPhase\"},{\"type\":\"CombatPhase\"}]} "
  -- Ral Zarek's -7: the count is a slot read, and only a count other than one
  -- is written.
  Spec.it s "MkTakeExtraTurn, a count bound earlier" $
    CommonSpec.assertCodec
      s
      TakeExtraTurn.codec
      ( TakeExtraTurn.MkTakeExtraTurn
          { TakeExtraTurn.player = PlayerRef.Relative PlayerRelation.You,
            TakeExtraTurn.skips = Set.empty,
            TakeExtraTurn.count = Quantity.InSlot (SlotName.MkSlotName (Text.pack "heads")),
            TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"skips\":[],\"count\":{\"type\":\"InSlot\",\"value\":\"heads\"}} "
  -- Emrakul, the Promised End: only a turn other than this one is written.
  Spec.it s "MkTakeExtraTurn, after the taker's next turn" $
    CommonSpec.assertCodec
      s
      TakeExtraTurn.codec
      ( TakeExtraTurn.MkTakeExtraTurn
          { TakeExtraTurn.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            TakeExtraTurn.skips = Set.empty,
            TakeExtraTurn.count = Quantity.Literal 1,
            TakeExtraTurn.after = ExtraTurnPlacement.TakersNextTurn
          }
      )
      " {\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"skips\":[],\"after\":\"TakersNextTurn\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TakeExtraTurn.codec
