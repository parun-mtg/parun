{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangedZonesSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExchangedZones as ExchangedZones
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExchangedZones as ExchangedZones
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.ZonePair as ZonePair

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExchangedZones" $ do
  Spec.it s "Own" $
    CommonSpec.assertCodec
      s
      ExchangedZones.codec
      (ExchangedZones.Own ZonePair.HandAndLibrary)
      " {\"type\":\"Own\",\"value\":\"HandAndLibrary\"} "
  Spec.it s "EachWith" $
    CommonSpec.assertCodec
      s
      ExchangedZones.codec
      (ExchangedZones.EachWith (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"EachWith\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
