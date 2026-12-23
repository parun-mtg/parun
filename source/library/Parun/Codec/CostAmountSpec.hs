{-# LANGUAGE Safe #-}

module Parun.Codec.CostAmountSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostAmount" $ do
  Spec.it s "Fixed" $
    CommonSpec.assertCodec
      s
      CostAmount.codec
      (CostAmount.Fixed 3)
      " {\"type\":\"Fixed\",\"value\":3} "
  Spec.it s "Announced" $
    CommonSpec.assertCodec
      s
      CostAmount.codec
      (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X")))
      " {\"type\":\"Announced\",\"value\":\"X\"} "
  Spec.it s "PlayerCount" $
    CommonSpec.assertCodec
      s
      CostAmount.codec
      (CostAmount.PlayerCount PlayerRelation.Opponent)
      " {\"type\":\"PlayerCount\",\"value\":\"Opponent\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CostAmount.codec
