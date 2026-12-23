{-# LANGUAGE Safe #-}

module Parun.Codec.RemovePlayerCountersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RemovePlayerCounters" $ do
  Spec.it s "no tally, the three keys alone" $
    CommonSpec.assertCodec
      s
      RemovePlayerCounters.codec
      ( RemovePlayerCounters.MkRemovePlayerCounters
          { RemovePlayerCounters.player = PlayerRef.Relative PlayerRelation.You,
            RemovePlayerCounters.kind = PlayerCounterKind.Rad,
            RemovePlayerCounters.quantity = Quantity.Literal 2,
            RemovePlayerCounters.tally = Nothing
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Rad\",\"quantity\":{\"type\":\"Literal\",\"value\":2}} "
  Spec.it s "a tally, Leeches' \"that much\"" $
    CommonSpec.assertCodec
      s
      RemovePlayerCounters.codec
      ( RemovePlayerCounters.MkRemovePlayerCounters
          { RemovePlayerCounters.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            RemovePlayerCounters.kind = PlayerCounterKind.Poison,
            RemovePlayerCounters.quantity = Quantity.Literal 3,
            RemovePlayerCounters.tally = Just (SlotName.MkSlotName (Text.pack "lost"))
          }
      )
      " {\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"kind\":\"Poison\",\"quantity\":{\"type\":\"Literal\",\"value\":3},\"tally\":\"lost\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RemovePlayerCounters.codec
