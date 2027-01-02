{-# LANGUAGE Safe #-}

module Parun.Codec.CombineSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Combine as Combine
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.CombineAs as CombineAs
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Combine" $ do
  Spec.it s "MkCombine" $
    CommonSpec.assertCodec
      s
      Combine.codec
      (Combine.MkCombine {Combine.card = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")), Combine.host = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "host")), Combine.origin = Just Zone.Graveyard, Combine.as = CombineAs.Augmenting})
      " {\"card\":{\"type\":\"InSlot\",\"value\":\"self\"},\"host\":{\"type\":\"InSlot\",\"value\":\"host\"},\"origin\":\"Graveyard\"} "
