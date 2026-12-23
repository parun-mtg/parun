{-# LANGUAGE Safe #-}

module Parun.Codec.HostOfBoundSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.HostOfBound as HostOfBound
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HostOfBound" $ do
  -- CR 303.4b: the bearer is a slot; the filter is omitted when any host does.
  Spec.it s "MkHostOfBound, no filter" $
    CommonSpec.assertCodec
      s
      HostOfBound.codec
      (HostOfBound.MkHostOfBound {HostOfBound.slot = SlotName.MkSlotName (Text.pack "self"), HostOfBound.filter = Nothing, HostOfBound.leftFirst = False})
      " {\"slot\":\"self\"} "
  Spec.it s "MkHostOfBound, with a filter" $
    CommonSpec.assertCodec
      s
      HostOfBound.codec
      (HostOfBound.MkHostOfBound {HostOfBound.slot = SlotName.MkSlotName (Text.pack "self"), HostOfBound.filter = Just (Filter.HasCardType CardType.Creature), HostOfBound.leftFirst = False})
      " {\"slot\":\"self\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "MkHostOfBound, a host that left first" $
    CommonSpec.assertCodec
      s
      HostOfBound.codec
      (HostOfBound.MkHostOfBound {HostOfBound.slot = SlotName.MkSlotName (Text.pack "self"), HostOfBound.filter = Nothing, HostOfBound.leftFirst = True})
      " {\"slot\":\"self\",\"leftFirst\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s HostOfBound.codec
