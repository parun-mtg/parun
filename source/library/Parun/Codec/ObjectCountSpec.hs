{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectCountSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectCount" $ do
  Spec.it s "Fixed" $
    CommonSpec.assertCodec
      s
      ObjectCount.codec
      (ObjectCount.Exactly (CostAmount.Fixed 2))
      " {\"type\":\"Fixed\",\"value\":2} "
  Spec.it s "Announced" $
    CommonSpec.assertCodec
      s
      ObjectCount.codec
      (ObjectCount.Exactly (CostAmount.Announced (SlotName.MkSlotName (Text.pack "x"))))
      " {\"type\":\"Announced\",\"value\":\"x\"} "
  Spec.it s "PlayerCount" $
    CommonSpec.assertCodec
      s
      ObjectCount.codec
      (ObjectCount.Exactly (CostAmount.PlayerCount PlayerRelation.Opponent))
      " {\"type\":\"PlayerCount\",\"value\":\"Opponent\"} "
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      ObjectCount.codec
      ObjectCount.Every
      " {\"type\":\"Every\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ObjectCount.codec
