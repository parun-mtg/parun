{-# LANGUAGE Safe #-}

module Parun.Codec.LaterPaymentSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LaterPayment as LaterPayment
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Uses as Uses

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LaterPayment" $ do
  -- CR 116.2c: Guardian Angel's "until end of turn, you may pay {1}".
  Spec.it s "a duration, a cost and what a payment runs" $
    CommonSpec.assertCodec
      s
      (LaterPayment.codec Common.text)
      LaterPayment.MkLaterPayment
        { LaterPayment.duration = Duration.UntilEndOfTurn,
          LaterPayment.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []},
          LaterPayment.payer = PlayerRef.Relative PlayerRelation.You,
          LaterPayment.effects = Seq.singleton (Text.pack "shield"),
          LaterPayment.uses = Uses.Unlimited
        }
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"effects\":[\"shield\"]} "
  -- Frogkin Kidnapper's "its owner may pay {3}".
  Spec.it s "a payer other than you" $
    CommonSpec.assertCodec
      s
      (LaterPayment.codec Common.text)
      LaterPayment.MkLaterPayment
        { LaterPayment.duration = Duration.UntilEndOfTurn,
          LaterPayment.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []},
          LaterPayment.payer = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "owner")),
          LaterPayment.effects = Seq.singleton (Text.pack "shield"),
          LaterPayment.uses = Uses.Unlimited
        }
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"payer\":{\"type\":\"InSlot\",\"value\":\"owner\"},\"effects\":[\"shield\"]} "
  -- Keyword.SuperHaste's debt, paid once.
  Spec.it s "one payment" $
    CommonSpec.assertCodec
      s
      (LaterPayment.codec Common.text)
      LaterPayment.MkLaterPayment
        { LaterPayment.duration = Duration.DuringYourNextTurn,
          LaterPayment.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []},
          LaterPayment.payer = PlayerRef.Relative PlayerRelation.You,
          LaterPayment.effects = Seq.empty,
          LaterPayment.uses = Uses.Once
        }
      " {\"duration\":{\"type\":\"DuringYourNextTurn\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"effects\":[],\"uses\":\"Once\"} "
