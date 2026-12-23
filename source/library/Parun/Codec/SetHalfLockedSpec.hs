{-# LANGUAGE Safe #-}

module Parun.Codec.SetHalfLockedSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SetHalfLocked as SetHalfLocked
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SetHalfLocked" $ do
  -- CR 709.5g: lock a half of the ref's permanent.
  Spec.it s "MkSetHalfLocked, the lock setting" $
    CommonSpec.assertCodec
      s
      SetHalfLocked.codec
      ( SetHalfLocked.MkSetHalfLocked
          { SetHalfLocked.every = False,
            SetHalfLocked.locked = True,
            SetHalfLocked.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))
          }
      )
      " {\"every\":false,\"locked\":true,\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 709.5f: and unlock every locked one. Both settings of both keys, since
  -- the wire tells them apart by one key each and a card that wrote the wrong one
  -- reads as the other rule, or as the other quantity.
  Spec.it s "MkSetHalfLocked, the unlock setting" $
    CommonSpec.assertCodec
      s
      SetHalfLocked.codec
      ( SetHalfLocked.MkSetHalfLocked
          { SetHalfLocked.every = True,
            SetHalfLocked.locked = False,
            SetHalfLocked.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))
          }
      )
      " {\"every\":true,\"locked\":false,\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SetHalfLocked.codec
