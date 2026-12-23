{-# LANGUAGE Safe #-}

module Parun.Codec.RecipientRefSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RecipientRef as RecipientRef
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RecipientRef" $ do
  -- Alluring Siren's "attacks you".
  Spec.it s "Players" $
    CommonSpec.assertCodec
      s
      RecipientRef.codec
      (RecipientRef.Players (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"Players\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- Gideon Jura's "attack Gideon Jura".
  Spec.it s "Permanents" $
    CommonSpec.assertCodec
      s
      RecipientRef.codec
      (RecipientRef.Permanents (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"Permanents\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RecipientRef.codec
