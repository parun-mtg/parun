{-# LANGUAGE Safe #-}

module Parun.Codec.AttackedBySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackedBy as AttackedBy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackedBy as AttackedBy
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackedBy" $ do
  Spec.it s "a player or planeswalker" $
    CommonSpec.assertCodec s AttackedBy.codec (AttackedBy.MkAttackedBy {AttackedBy.slot = SlotName.MkSlotName (Text.pack "self"), AttackedBy.battles = False}) " {\"slot\":\"self\"} "
  Spec.it s "a battle too" $
    CommonSpec.assertCodec s AttackedBy.codec (AttackedBy.MkAttackedBy {AttackedBy.slot = SlotName.MkSlotName (Text.pack "self"), AttackedBy.battles = True}) " {\"slot\":\"self\",\"battles\":true} "
