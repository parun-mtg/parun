{-# LANGUAGE Safe #-}

module Parun.Codec.SlotChooserSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SlotChooser as SlotChooser
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SlotChooser" $ do
  Spec.it s "MkSlotChooser, an opponent binding no seat (Cuombajj Witches)" $
    Common.assertCodec
      s
      SlotChooser.codec
      (SlotChooser.MkSlotChooser (PlayerRef.Relative PlayerRelation.Opponent) Nothing)
      " {\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"}} "
  Spec.it s "MkSlotChooser, an opponent bound for the Filter (Evangelize)" $
    Common.assertCodec
      s
      SlotChooser.codec
      (SlotChooser.MkSlotChooser (PlayerRef.Relative PlayerRelation.Opponent) (Just (SlotName.MkSlotName (Text.pack "chooser"))))
      " {\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"slot\":\"chooser\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s SlotChooser.codec
