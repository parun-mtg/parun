{-# LANGUAGE Safe #-}

module Parun.Codec.RemoveFromGameSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RemoveFromGame as RemoveFromGame
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.RemoveFromGame as RemoveFromGame
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RemoveFromGame" $ do
  Spec.it s "Objects (AWOL)" $
    CommonSpec.assertCodec
      s
      RemoveFromGame.codec
      (RemoveFromGame.Objects (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))))
      " {\"type\":\"Objects\",\"value\":{\"type\":\"InSlot\",\"value\":\"exiled\"}} "
  Spec.it s "ChosenName (Look at Me, I'm the DCI)" $
    CommonSpec.assertCodec
      s
      RemoveFromGame.codec
      RemoveFromGame.ChosenName
      " {\"type\":\"ChosenName\"} "
  Spec.it s "FromSideboard (Jester's Sombrero)" $
    CommonSpec.assertCodec
      s
      RemoveFromGame.codec
      (RemoveFromGame.FromSideboard (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player"))) 3)
      " {\"type\":\"FromSideboard\",\"value\":{\"count\":3,\"player\":{\"type\":\"InSlot\",\"value\":\"player\"}}} "
