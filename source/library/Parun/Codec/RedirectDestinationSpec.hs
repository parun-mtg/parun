{-# LANGUAGE Safe #-}

module Parun.Codec.RedirectDestinationSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.RedirectDestination as RedirectDestination
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.ObjectRef as ObjectRef.Type
import qualified Parun.Types.RedirectDestination as RedirectDestination.Type
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RedirectDestination" $ do
  Spec.it s "Fixed" $
    Common.assertCodec
      s
      (RedirectDestination.codec ObjectRef.codec)
      (RedirectDestination.Type.Fixed (ObjectRef.Type.InSlot (SlotName.MkSlotName (Text.pack "you"))))
      " {\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"you\"}} "
  Spec.it s "ControllerOf" $
    Common.assertCodec
      s
      (RedirectDestination.codec ObjectRef.codec)
      (RedirectDestination.Type.ControllerOf DamageDirection.DealtTo)
      " {\"type\":\"ControllerOf\",\"value\":\"DealtTo\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s (RedirectDestination.codec ObjectRef.codec)
