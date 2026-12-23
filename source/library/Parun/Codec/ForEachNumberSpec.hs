{-# LANGUAGE Safe #-}

module Parun.Codec.ForEachNumberSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForEachNumber as ForEachNumber
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | Instantiated at 'Text.Text' for Parun.Codec.ForEachSpec's reason.
codec :: Codec.Codec (ForEachNumber.ForEachNumber Text.Text)
codec = ForEachNumber.codec Common.text

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForEachNumber" $ do
  -- Ornate Imitations' shape: up to the spell's X.
  Spec.it s "MkForEachNumber" $
    CommonSpec.assertCodec
      s
      codec
      ( ForEachNumber.MkForEachNumber
          { ForEachNumber.upTo = Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")),
            ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"),
            ForEachNumber.body = Seq.fromList [Text.pack "first", Text.pack "second"],
            ForEachNumber.payGate = Nothing,
            ForEachNumber.individually = False
          }
      )
      " {\"upTo\":{\"type\":\"InSlot\",\"value\":\"X\"},\"slot\":\"number\",\"body\":[\"first\",\"second\"]} "
  -- Expansion Algorithm's "proliferate X times".
  Spec.it s "MkForEachNumber processed individually" $
    CommonSpec.assertCodec
      s
      codec
      ( ForEachNumber.MkForEachNumber
          { ForEachNumber.upTo = Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")),
            ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"),
            ForEachNumber.body = Seq.singleton (Text.pack "proliferate"),
            ForEachNumber.payGate = Nothing,
            ForEachNumber.individually = True
          }
      )
      " {\"upTo\":{\"type\":\"InSlot\",\"value\":\"X\"},\"slot\":\"number\",\"body\":[\"proliferate\"],\"individually\":true} "
  -- Delaying Shield's "for each delay counter removed this way, you lose 1
  -- life unless you pay {1}{W}": CR 118.12a's gate offered per number.
  Spec.it s "MkForEachNumber with a pay gate" $
    CommonSpec.assertCodec
      s
      codec
      ( ForEachNumber.MkForEachNumber
          { ForEachNumber.upTo = Quantity.InSlot (SlotName.MkSlotName (Text.pack "removed")),
            ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"),
            ForEachNumber.body = Seq.singleton (Text.pack "lose"),
            ForEachNumber.payGate =
              Just
                PayGate.MkPayGate
                  { PayGate.payer = PlayerRef.Relative PlayerRelation.You,
                    PayGate.grouping = PayerGrouping.Severally,
                    PayGate.cost = CostChoice.MkCostChoice (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) [] :| []),
                    PayGate.basis = Nothing,
                    PayGate.branch = PayBranch.IfNotPaid,
                    PayGate.obligation = PayObligation.Optional,
                    PayGate.perEach = Nothing,
                    PayGate.x = Nothing,
                    PayGate.offeredAt = Nothing,
                    PayGate.marks = Map.empty
                  },
            ForEachNumber.individually = False
          }
      )
      " {\"upTo\":{\"type\":\"InSlot\",\"value\":\"removed\"},\"slot\":\"number\",\"body\":[\"lose\"],\"payGate\":{\"payer\":{\"type\":\"Relative\",\"value\":\"You\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"branch\":\"IfNotPaid\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
