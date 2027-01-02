{-# LANGUAGE Safe #-}

module Parun.Codec.UntapSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Untap as Untap
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Untap as Untap

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Untap" $ do
  Spec.it s "an untapper: both keys are written" $
    CommonSpec.assertCodec
      s
      Untap.codec
      (Untap.MkUntap (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player")))))
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"untapper\":{\"type\":\"InSlot\",\"value\":\"player\"}} "
  Spec.it s "rejects one with no untapper" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode Untap.codec =<< Common.parse (Text.pack "{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}")))
      "expected a decode failure"
