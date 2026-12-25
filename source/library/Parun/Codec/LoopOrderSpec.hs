{-# LANGUAGE Safe #-}

module Parun.Codec.LoopOrderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoopOrder as LoopOrder
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SeatSide as SeatSide

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoopOrder" $ do
  Spec.it s "Apnap" $
    CommonSpec.assertCodec s LoopOrder.codec LoopOrder.Apnap " {\"type\":\"Apnap\"} "
  Spec.it s "StartingWith" $
    CommonSpec.assertCodec s LoopOrder.codec (LoopOrder.StartingWith (PlayerRef.Relative PlayerRelation.You) Nothing) " {\"type\":\"StartingWith\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "StartingWith, toward a side" $
    CommonSpec.assertCodec s LoopOrder.codec (LoopOrder.StartingWith (PlayerRef.Relative PlayerRelation.You) (Just SeatSide.Rightward)) " {\"type\":\"StartingWith\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"toward\":\"Rightward\"}} "
  Spec.it s "ByController" $
    CommonSpec.assertCodec s LoopOrder.codec LoopOrder.ByController " {\"type\":\"ByController\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s LoopOrder.codec
