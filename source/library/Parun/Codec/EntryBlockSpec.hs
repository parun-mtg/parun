{-# LANGUAGE Safe #-}

module Parun.Codec.EntryBlockSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryBlock as EntryBlock
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryBlock" $ do
  Spec.it s "Chosen" $
    CommonSpec.assertCodec s EntryBlock.codec EntryBlock.Chosen " {\"type\":\"Chosen\"} "
  Spec.it s "Specified" $
    CommonSpec.assertCodec
      s
      EntryBlock.codec
      (EntryBlock.Specified (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"Specified\",\"value\":\"target\"} "
  Spec.it s "SameAs" $
    CommonSpec.assertCodec
      s
      EntryBlock.codec
      (EntryBlock.SameAs (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"SameAs\",\"value\":\"target\"} "
