{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypesHeldSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SubtypesHeld as SubtypesHeld
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SubtypesHeld as SubtypesHeld

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SubtypesHeld" $ do
  let held = SubtypesHeld.MkSubtypesHeld (SlotName.MkSlotName (Text.pack "cards"))
  Spec.it s "any of them" $ CommonSpec.assertCodec s SubtypesHeld.codec (held False) " {\"slot\":\"cards\"} "
  Spec.it s "the most common" $ CommonSpec.assertCodec s SubtypesHeld.codec (held True) " {\"mostCommon\":true,\"slot\":\"cards\"} "
