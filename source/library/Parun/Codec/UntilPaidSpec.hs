{-# LANGUAGE Safe #-}

module Parun.Codec.UntilPaidSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.UntilPaid as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.UntilPaid as UntilPaid

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.UntilPaid" $ do
  let one = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []
  Spec.it s "MkUntilPaid, the default payer elided" $
    CommonSpec.assertCodec
      s
      Codec.codec
      (UntilPaid.MkUntilPaid (PlayerRef.Relative PlayerRelation.You) (Just one) Nothing)
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}} "
  Spec.it s "MkUntilPaid, a payer named by slot" $
    CommonSpec.assertCodec
      s
      Codec.codec
      (UntilPaid.MkUntilPaid (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (Just one) Nothing)
      " {\"payer\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}} "
  Spec.it s "MkUntilPaid, the source's ransom or an event" $
    CommonSpec.assertCodec
      s
      Codec.codec
      (UntilPaid.MkUntilPaid (PlayerRef.Relative PlayerRelation.You) Nothing (Just DurationEvent.SourceLeftBattlefield))
      " {\"orEvent\":{\"type\":\"SourceLeftBattlefield\"}} "
