{-# LANGUAGE Safe #-}

module Parun.Codec.AgainSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Again as Again
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Again as Again
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Again" $ do
  Spec.it s "AskPlayer" $
    CommonSpec.assertCodec s Again.codec (Again.AskPlayer (PlayerRef.Relative PlayerRelation.You)) " {\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- Another Round's "X more times".
  Spec.it s "MoreTimes" $
    CommonSpec.assertCodec s Again.codec (Again.MoreTimes (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")))) " {\"type\":\"MoreTimes\",\"value\":{\"type\":\"InSlot\",\"value\":\"X\"}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Again.codec
