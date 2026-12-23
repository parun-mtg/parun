{-# LANGUAGE Safe #-}

module Parun.Codec.RepeatIfSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RepeatIf as RepeatIf
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.SlotName as SlotName

-- | Instantiated at 'Text.Text' for Parun.Codec.ForEachSpec's reason.
codec :: Codec.Codec (RepeatIf.RepeatIf Text.Text)
codec = RepeatIf.codec Common.text

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RepeatIf" $ do
  -- Grist, the Hunger Tide's shape. The two effect lists differ in length, so a
  -- codec that swapped them is caught.
  Spec.it s "MkRepeatIf" $
    CommonSpec.assertCodec
      s
      codec
      ( RepeatIf.MkRepeatIf
          { RepeatIf.process = Seq.fromList [Text.pack "create", Text.pack "mill"],
            RepeatIf.condition = Condition.Compares (Compares.MkCompares (Quantity.InSlot (SlotName.MkSlotName (Text.pack "milled"))) Comparison.AtLeast (Quantity.Literal 1)),
            RepeatIf.ifHolds = Seq.singleton (Text.pack "counter"),
            RepeatIf.across = Set.empty
          }
      )
      " {\"process\":[\"create\",\"mill\"],\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"InSlot\",\"value\":\"milled\"},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"ifHolds\":[\"counter\"]} "
  -- Demonlord Belzenlok's shape: a slot joined across runs.
  Spec.it s "MkRepeatIf with across" $
    CommonSpec.assertCodec
      s
      codec
      ( RepeatIf.MkRepeatIf
          { RepeatIf.process = Seq.singleton (Text.pack "exile"),
            RepeatIf.condition = Condition.Compares (Compares.MkCompares (Quantity.InSlot (SlotName.MkSlotName (Text.pack "put"))) Comparison.AtLeast (Quantity.Literal 1)),
            RepeatIf.ifHolds = Seq.empty,
            RepeatIf.across = Set.singleton (SlotName.MkSlotName (Text.pack "put"))
          }
      )
      " {\"process\":[\"exile\"],\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"InSlot\",\"value\":\"put\"},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"ifHolds\":[],\"across\":[\"put\"]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
