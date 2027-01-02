{-# LANGUAGE Safe #-}

module Parun.Codec.PairSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Pair as Pair
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Pair as Pair
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  Spec.describe s "Parun.Codec.Pair" . Spec.it s "MkPair, every key" $
    CommonSpec.assertCodec
      s
      Pair.codec
      (Pair.MkPair (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became"))) CardType.Battle)
      " {\"partner\":{\"type\":\"InSlot\",\"value\":\"became\"},\"partnerType\":\"Battle\"} "
