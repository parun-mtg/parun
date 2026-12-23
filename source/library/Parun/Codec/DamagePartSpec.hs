{-# LANGUAGE Safe #-}

module Parun.Codec.DamagePartSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamagePart as DamagePart
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamagePart" $ do
  -- One recipient description and the amount each of its recipients gets.
  Spec.it s "MkDamagePart" $
    CommonSpec.assertCodec
      s
      DamagePart.codec
      ( DamagePart.MkDamagePart
          { DamagePart.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            DamagePart.quantity = Quantity.Literal 4
          }
      )
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":4}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DamagePart.codec
