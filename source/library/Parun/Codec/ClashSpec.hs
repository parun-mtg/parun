{-# LANGUAGE Safe #-}

module Parun.Codec.ClashSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Clash as Clash
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Clash" $ do
  Spec.it s "MkClash" $
    CommonSpec.assertCodec
      s
      Clash.codec
      Clash.MkClash {Clash.slot = SlotName.MkSlotName (Text.pack "won"), Clash.opponent = Nothing}
      " {\"slot\":\"won\"} "
  Spec.it s "with the opponent bound" $
    CommonSpec.assertCodec
      s
      Clash.codec
      Clash.MkClash {Clash.slot = SlotName.MkSlotName (Text.pack "won"), Clash.opponent = Just (SlotName.MkSlotName (Text.pack "opponent"))}
      " {\"opponent\":\"opponent\",\"slot\":\"won\"} "
