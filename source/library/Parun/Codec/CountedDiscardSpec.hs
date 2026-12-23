{-# LANGUAGE Safe #-}

module Parun.Codec.CountedDiscardSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CountedDiscard as CountedDiscard
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CountedDiscard" $ do
  -- The bound slot is ELIDED when absent, so this is byte-identical to what the
  -- two-field record wrote before the slot existed.
  Spec.it s "MkCountedDiscard, both keys" $
    CommonSpec.assertCodec
      s
      CountedDiscard.codec
      ( CountedDiscard.MkCountedDiscard
          { CountedDiscard.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player")),
            CountedDiscard.quantity = Quantity.Literal 1,
            CountedDiscard.discarded = Nothing,
            CountedDiscard.revealed = False
          }
      )
      " {\"player\":{\"type\":\"InSlot\",\"value\":\"player\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "MkCountedDiscard, with the discarded slot" $
    CommonSpec.assertCodec
      s
      CountedDiscard.codec
      ( CountedDiscard.MkCountedDiscard
          { CountedDiscard.player = PlayerRef.Relative PlayerRelation.Opponent,
            CountedDiscard.quantity = Quantity.Literal 1,
            CountedDiscard.discarded = Just (SlotName.MkSlotName (Text.pack "discarded")),
            CountedDiscard.revealed = False
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"discarded\":\"discarded\"} "
  Spec.it s "MkCountedDiscard, revealed" $
    CommonSpec.assertCodec
      s
      CountedDiscard.codec
      ( CountedDiscard.MkCountedDiscard
          { CountedDiscard.player = PlayerRef.Relative PlayerRelation.AnyPlayer,
            CountedDiscard.quantity = Quantity.Literal 1,
            CountedDiscard.discarded = Nothing,
            CountedDiscard.revealed = True
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"revealed\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CountedDiscard.codec
