{-# LANGUAGE Safe #-}

module Parun.Codec.TurnScopeSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TurnScope" $ do
  Spec.it s "PlayersTurn Relative" $
    CommonSpec.assertCodec
      s
      TurnScope.codec
      (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "PlayersTurn" $
    CommonSpec.assertCodec
      s
      TurnScope.codec
      (TurnScope.PlayersTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Host (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"PlayersTurn\",\"value\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Host\",\"slot\":\"self\"}}} "
  Spec.it s "FirstTurnOfGame" $
    CommonSpec.assertCodec s TurnScope.codec TurnScope.FirstTurnOfGame " {\"type\":\"FirstTurnOfGame\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TurnScope.codec
